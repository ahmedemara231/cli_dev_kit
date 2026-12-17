import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'dart_directive_checks.dart';
import 'dart_inheritance_checks.dart';
import 'dart_source_checks.dart';
import 'maintenance.dart' show GitChangeSet;
import 'project.dart' show validateRelativePath;
import 'semantic_version.dart';

/// Reads project-local skill manifests and evaluates declarative, path-based
/// rules. External scripts and human review remain outside this service.
class GuidanceService {
  GuidanceService(Directory root, this.config)
    : _root = root.resolveSymbolicLinksSync();

  final String _root;
  final Map<String, dynamic> config;

  static const _defaultSkillRoots = ['skills', '.devkit/skills'];
  static const discoveryDirectories = [..._defaultSkillRoots, _managedStorage];

  /// Discovers SKILL.md files directly inside skills/ and .devkit/skills/ or
  /// one child directory below them. The project can supply exact project-
  /// relative manifest or skill directory paths in its top-level skills list.
  List<Map<String, Object?>> listSkills() => _listSkills();

  /// Lists complete managed versions and flags incomplete catalog evidence.
  Future<Map<String, Object?>> listManagedSkills() async {
    const limit = 1024;
    final selected = _configuredSkillPaths() ?? const <String>{};
    final skills = <Map<String, Object>>[];
    final skipped = <String, int>{};
    var visited = 0;

    void skip(String reason) =>
        skipped.update(reason, (count) => count + 1, ifAbsent: () => 1);
    Map<String, Object?> result() => {
      'status': skipped.isEmpty ? 'complete' : 'partial',
      'skills': skills,
      'skipped': {
        for (final key in skipped.keys.toList()..sort()) key: skipped[key],
      },
    };
    Map<String, Object?> overflow() => {
      'status': 'partial',
      'skills': const [],
      'skipped': {'entry_limit': 1},
    };

    final devkit = _type('.devkit');
    if (devkit == FileSystemEntityType.notFound) return result();
    if (devkit != FileSystemEntityType.directory) {
      skip('blocked_catalog_path');
      return result();
    }
    final catalog = _type(_managedStorage);
    if (catalog == FileSystemEntityType.notFound) return result();
    if (catalog != FileSystemEntityType.directory) {
      skip('blocked_catalog_path');
      return result();
    }
    await for (final versionEntry in _catalogEntries(_managedStorage, skip)) {
      if (++visited > limit) return overflow();
      final version = p.basename(versionEntry.path);
      final versionPath = '$_managedStorage/$version';
      if (!isManagedSkillVersion(version) || version != version.toLowerCase()) {
        skip('invalid_record');
        continue;
      }
      if (!_catalogDirectory(versionPath, skip)) continue;
      await for (final skillEntry in _catalogEntries(versionPath, skip)) {
        if (++visited > limit) return overflow();
        final name = p.basename(skillEntry.path);
        final directory = '$versionPath/$name';
        if (!isSkillName(name) || !_safeResourcePath(directory)) {
          skip('invalid_record');
          continue;
        }
        if (!_catalogDirectory(directory, skip)) continue;
        final path = '$directory/SKILL.md';
        final manifestType = _type(path);
        if (manifestType != FileSystemEntityType.file) {
          skip(
            manifestType == FileSystemEntityType.link
                ? 'symbolic_link'
                : 'incomplete_record',
          );
          continue;
        }
        try {
          final skill = _readSkill(path);
          skills.add({
            'name': name,
            'version': skill['version'] as String,
            'path': path,
            'selected': selected.contains(path),
          });
        } on FormatException {
          skip('invalid_record');
        } on FileSystemException {
          skip('incomplete_record');
        }
      }
    }
    skills.sort((a, b) {
      final name = (a['name'] as String).compareTo(b['name'] as String);
      return name != 0
          ? name
          : (a['version'] as String).compareTo(b['version'] as String);
    });
    return result();
  }

  bool _catalogDirectory(String path, void Function(String) skip) {
    final type = _type(path);
    if (type == FileSystemEntityType.directory) return true;
    skip(
      type == FileSystemEntityType.link ? 'symbolic_link' : 'invalid_record',
    );
    return false;
  }

  Stream<FileSystemEntity> _catalogEntries(
    String directory,
    void Function(String) skip,
  ) async* {
    try {
      if (!_catalogDirectory(directory, skip)) return;
      await for (final entry in Directory(
        _resolve(directory),
      ).list(followLinks: false)) {
        yield entry;
      }
    } on FileSystemException {
      skip('unreadable_directory');
    }
  }

  /// Returns the manifest metadata for the exact project-local skill name.
  Map<String, Object?> inspectSkill(String name, {String? version}) {
    if (!isSkillName(name)) {
      throw const FormatException(
        'Supply a skill name with up to 64 lowercase letters, digits, '
        'or single hyphens. Run devkit skill list to see available names.',
      );
    }
    if (version != null) {
      final exact = _managedVersion(version);
      final path = '${_managedDirectory(name, exact)}/SKILL.md';
      final skill = _readSkill(path);
      if (skill['version'] != exact) {
        throw const FormatException(
          'Installed skill version does not match the requested version.',
        );
      }
      return skill;
    }
    final skills = _listSkills(name: name);
    if (skills.isEmpty) {
      throw FormatException(
        'Unknown skill "$name". Run devkit skill list to see available names.',
      );
    }
    return skills.single;
  }

  /// Checks exact active manifest paths without exposing skill metadata.
  Map<String, String> skillReferenceStatuses(List<String> paths) {
    final results = <String, String>{};
    final references = <String, String>{};
    for (final path in paths) {
      final name = _skillDirectoryName(path);
      try {
        validateRelativePath(path);
        if (p.posix.basename(path) == 'SKILL.md' && isSkillName(name)) {
          references[path] = name;
          continue;
        }
      } on FormatException {
        // Invalid paths must not reach filesystem lookup.
      }
      results[path] = 'invalid_scope';
    }

    if (references.isEmpty) return results;
    final Set<String>? selected;
    try {
      selected = _configuredSkillPaths();
    } on FormatException {
      return {
        ...results,
        for (final path in references.keys) path: 'invalid_record',
      };
    }
    final byName = <String, Set<String>>{};
    if (selected != null) {
      for (final path in selected) {
        byName.putIfAbsent(_skillDirectoryName(path), () => {}).add(path);
      }
    }

    final entries = <String, Set<String>>{};
    final observations = <String, String>{};
    final invalidNames = <String, bool>{};
    String observe(String path) => observations.putIfAbsent(
      path,
      () => _observeSkillReferencePath(path, entries),
    );
    for (final MapEntry(key: path, value: name) in references.entries) {
      final candidates = byName.putIfAbsent(
        name,
        () => {
          if (selected == null)
            for (final root in _defaultSkillRoots) ...{
              if (p.posix.basename(root) == name) '$root/SKILL.md',
              '$root/$name/SKILL.md',
            },
        },
      );
      if (!candidates.contains(path)) {
        results[path] = 'unselected';
        continue;
      }
      final evidence = observe(path);
      if (evidence != 'regular') {
        results[path] = evidence;
        continue;
      }
      final invalidName = invalidNames.putIfAbsent(
        name,
        // Exact name inspection requires every configured candidate to be
        // regular and rejects duplicate names among regular candidates.
        () => selected != null
            ? candidates.length > 1
            : candidates
                      .where((path) => observe(path) == 'regular')
                      .take(2)
                      .length ==
                  2,
      );
      if (invalidName) {
        results[path] = 'invalid_record';
        continue;
      }
      try {
        _readSkill(path);
        results[path] = 'resolved';
      } on FormatException {
        results[path] = 'invalid_record';
      } on FileSystemException {
        results[path] = 'invalid_record';
      }
    }
    return results;
  }

  String _observeSkillReferencePath(
    String path,
    Map<String, Set<String>> entries,
  ) {
    try {
      final parts = validateRelativePath(path);
      var parent = _root;
      for (var index = 0; index < parts.length; index++) {
        final part = parts[index];
        final absolute = p.join(parent, part);
        final type = FileSystemEntity.typeSync(absolute, followLinks: false);
        if (type == FileSystemEntityType.notFound) return 'missing';
        final names = entries.putIfAbsent(
          parent,
          () =>
              Directory(parent)
                  .listSync(followLinks: false)
                  .map((entry) => p.basename(entry.path))
                  .toSet(),
        );
        if (!names.contains(part)) return 'missing';
        final expected = index == parts.length - 1
            ? FileSystemEntityType.file
            : FileSystemEntityType.directory;
        if (type != expected) return 'invalid_record';
        parent = absolute;
      }
      return 'regular';
    } on FormatException {
      return 'invalid_record';
    } on FileSystemException {
      return 'invalid_record';
    }
  }

  /// Reports support file paths for the exact local skill without opening
  /// the files. Manifest inspection still reads only its front matter.
  Future<Map<String, Object?>> inspectSkillResources(
    String name, {
    String? version,
  }) async {
    final skill = inspectSkill(name, version: version);
    final root = p.posix.dirname(skill['path'] as String);
    return {...skill, 'resources': await _resourceInventory(root)};
  }

  /// Selects a specific Dart example in one active or exact managed skill.
  /// The caller applies the normal scoped file and content checks.
  String selectSkillExample(String name, String example, {String? version}) {
    final parts = example.split('/');
    if (parts.length < 2 ||
        parts.first != 'examples' ||
        !example.endsWith('.dart') ||
        example.length > 512 ||
        parts.any((part) => part.startsWith('.')) ||
        !_safeResourcePath(example)) {
      throw const FormatException(
        'Select a project-local Dart path under the skill examples directory.',
      );
    }
    final skill = inspectSkill(name, version: version);
    return "${p.posix.dirname(skill['path'] as String)}/$example";
  }

  /// Captures an explicit local bundle for create-only project installation.
  Future<
    ({
      String name,
      String manifest,
      String? version,
      bool discoverable,
      bool unchanged,
      Map<String, List<int>> files,
    })
  >
  planSkillInstall(
    String source, {
    bool versioned = false,
    bool synchronize = false,
  }) async {
    final sourcePath = _manifestPath(source);
    final sourceRoot = p.posix.dirname(sourcePath);
    final snapshot = _readSkillFrontMatter(sourcePath, captureFile: true);
    final metadata = _skillMetadata(sourcePath, snapshot.text);
    final name = metadata['name'] as String;
    final attributes = metadata['metadata'] as Map<String, String>?;
    final version = versioned || synchronize
        ? _managedVersion(attributes?['version'])
        : null;
    final destination = version == null
        ? '.devkit/skills/$name'
        : _managedDirectory(name, version);
    final manifest = '$destination/SKILL.md';
    final discoverable = _discoverableInstall(
      name,
      manifest,
      activeByDefault: version == null,
    );
    final inventory = await _resourceInventory(sourceRoot);
    if (inventory['status'] != 'complete') {
      final reasons = (inventory['skipped'] as Map).keys.join(', ');
      throw FormatException(
        'Skill resource inventory is incomplete ($reasons).',
      );
    }
    final manifestBytes = snapshot.contents!;
    final files = <String, List<int>>{manifest: manifestBytes};
    var remaining = _maxBundleBytes - manifestBytes.length;
    for (final resource in inventory['files'] as List<Map<String, String>>) {
      final path = resource['path']!;
      final bytes = _resourceBytes(
        '$sourceRoot/$path',
        min(remaining, _maxComparedFileBytes),
      );
      if (bytes == null) {
        throw const FormatException(
          'A skill resource is unreadable, changed during capture, or exceeds the bundle limits.',
        );
      }
      remaining -= bytes.length;
      files['$destination/$path'] = bytes;
    }
    final unchanged =
        synchronize && _type(manifest) != FileSystemEntityType.notFound;
    if (unchanged) {
      final installed = await planSkillInstall(manifest, versioned: true);
      if (installed.version != version ||
          files.length != installed.files.length ||
          files.entries.any(
            (entry) => !_equalBytes(entry.value, installed.files[entry.key]),
          )) {
        throw const FormatException(
          'Managed skill version conflicts with installed content. Supply a distinct version.',
        );
      }
    }
    return (
      name: name,
      manifest: manifest,
      version: version,
      discoverable: discoverable,
      unchanged: unchanged,
      files: files,
    );
  }

  static bool _equalBytes(List<int> expected, List<int>? actual) {
    if (actual == null || actual.length != expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (expected[i] != actual[i]) return false;
    }
    return true;
  }

  bool _discoverableInstall(
    String name,
    String manifest, {
    required bool activeByDefault,
  }) {
    final selected = _configuredSkillPaths();
    if (selected == null) {
      if (activeByDefault && _listSkills(name: name).isNotEmpty) {
        throw const FormatException(
          'A skill with this name is already discoverable.',
        );
      }
      return activeByDefault;
    }
    if (!selected.contains(manifest)) return false;
    if (selected.any(
      (path) =>
          path != manifest &&
          _skillDirectoryName(path) == name &&
          _type(path) == FileSystemEntityType.file,
    )) {
      throw const FormatException(
        'A skill with this name is already discoverable.',
      );
    }
    return true;
  }

  Set<String>? _configuredSkillPaths() {
    if (!config.containsKey('skills')) return null;
    return _strings(config['skills'], 'skills').map((path) {
      _checkRelative(path);
      return p.posix.basename(path) == 'SKILL.md' ? path : '$path/SKILL.md';
    }).toSet();
  }

  static const _managedStorage = '.devkit/skill-versions';

  static String _managedDirectory(String name, String version) =>
      '$_managedStorage/${version.toLowerCase()}/$name';

  static String _managedVersion(Object? value) {
    if (value is! String || !isManagedSkillVersion(value)) {
      throw const FormatException(
        'A managed skill requires metadata.version with an exact semantic version.',
      );
    }
    return value;
  }

  /// Checks exact version labels supported by the managed skill catalog.
  static bool isManagedSkillVersion(String value) =>
      value.length <= 128 && isExactSemanticVersion(value);

  Uint8List? _resourceBytes(String relative, int maximum) {
    try {
      if (_type(relative) != FileSystemEntityType.file) return null;
      final input = File(_resolve(relative)).openSync();
      try {
        return _readStableSlice(input, 0, maximum);
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// Compares two exact local skill copies without emitting their contents.
  Future<Map<String, Object?>> diffSkills(String before, String after) async {
    final beforePath = _manifestPath(before);
    final afterPath = _manifestPath(after);
    final beforeHeader = _readSkillFrontMatter(beforePath, digestBody: true);
    final afterHeader = _readSkillFrontMatter(afterPath, digestBody: true);
    final old = _skillMetadata(beforePath, beforeHeader.text)..remove('path');
    final next = _skillMetadata(afterPath, afterHeader.text)..remove('path');
    final metadata = {
      ...old.keys,
      ...next.keys,
    }.where((key) => !_equalMetadata(old[key], next[key])).toList()..sort();
    final instructions =
        beforeHeader.bodyDigest == null || afterHeader.bodyDigest == null
        ? 'unverified'
        : beforeHeader.bodyDigest == afterHeader.bodyDigest
        ? 'unchanged'
        : 'changed';
    final resources = await _diffResources(
      p.posix.dirname(beforePath),
      p.posix.dirname(afterPath),
    );
    final complete =
        instructions != 'unverified' &&
        resources['before_inventory'] == 'complete' &&
        resources['after_inventory'] == 'complete' &&
        (resources['unverified'] as List).isEmpty;
    return {
      'status': complete ? 'complete' : 'partial',
      'before': beforePath,
      'after': afterPath,
      'metadata_changed_fields': metadata,
      'instructions': instructions,
      'resources': resources,
    };
  }

  static String _manifestPath(String relative) {
    validateRelativePath(relative);
    return p.posix.basename(relative) == 'SKILL.md'
        ? relative
        : '$relative/SKILL.md';
  }

  static bool _equalMetadata(Object? a, Object? b) =>
      a == b ||
      a is Map<String, String> &&
          b is Map<String, String> &&
          a.length == b.length &&
          a.entries.every((entry) => b[entry.key] == entry.value);

  Future<Map<String, Object?>> _diffResources(
    String before,
    String after,
  ) async {
    final old = await _resourceInventory(before);
    final next = await _resourceInventory(after);
    Set<String> paths(Map<String, Object?> inventory) => {
      for (final file in inventory['files'] as List<Map<String, String>>)
        file['path']!,
    };

    final oldPaths = paths(old);
    final nextPaths = paths(next);
    final complete =
        old['status'] == 'complete' && next['status'] == 'complete';
    final changed = <String>[];
    final unverified = <String>[];
    var remaining = _maxBundleBytes;
    Digest? digest(String root, String resource) {
      final relative = '$root/$resource';
      try {
        if (_type(relative) != FileSystemEntityType.file) return null;
        final file = File(_resolve(relative)).openSync();
        try {
          final length = file.lengthSync();
          if (length > _maxComparedFileBytes || length > remaining) return null;
          final bytes = file.readSync(length);
          remaining -= bytes.length;
          if (bytes.length != length ||
              file.lengthSync() != length ||
              file.readByteSync() != -1) {
            return null;
          }
          return sha256.convert(bytes);
        } finally {
          file.closeSync();
        }
      } on FileSystemException {
        return null;
      }
    }

    for (final path in oldPaths.intersection(nextPaths).toList()..sort()) {
      final previous = digest(before, path);
      final current = previous == null ? null : digest(after, path);
      if (previous == null || current == null) {
        unverified.add(path);
      } else if (previous != current) {
        changed.add(path);
      }
    }
    return {
      'added': complete
          ? (nextPaths.difference(oldPaths).toList()..sort())
          : <String>[],
      'removed': complete
          ? (oldPaths.difference(nextPaths).toList()..sort())
          : <String>[],
      'changed': changed,
      'unverified': unverified,
      'before_inventory': old['status'],
      'after_inventory': next['status'],
      if (old['status'] == 'partial') 'before_skipped': old['skipped'],
      if (next['status'] == 'partial') 'after_skipped': next['skipped'],
    };
  }

  static const _maxComparedFileBytes = 1024 * 1024;
  static const _maxBundleBytes = 16 * 1024 * 1024;

  Future<Map<String, Object?>> _resourceInventory(String root) async {
    const kinds = {
      'assets': 'asset',
      'examples': 'example',
      'references': 'reference',
      'scripts': 'script',
    };
    const maxEntries = 512;
    const maxDepth = 8;
    final files = <Map<String, String>>[];
    final skipped = <String, int>{};
    final pending = [
      for (final entry in kinds.entries) (entry.key, entry.value, 0),
    ];
    var visited = 0;

    void skip(String reason) =>
        skipped.update(reason, (count) => count + 1, ifAbsent: () => 1);

    while (pending.isNotEmpty) {
      final (directory, kind, depth) = pending.removeLast();
      final scopedPath = '$root/$directory';
      try {
        final type = _type(scopedPath);
        if (type == FileSystemEntityType.notFound && depth == 0) continue;
        if (type != FileSystemEntityType.directory) {
          skip(
            type == FileSystemEntityType.link
                ? 'symbolic_link'
                : 'unavailable_path',
          );
          continue;
        }
        await for (final entity in Directory(
          _resolve(scopedPath),
        ).list(followLinks: false)) {
          if (++visited > maxEntries) {
            // Directory enumeration order varies by filesystem. Omit the
            // partial list on overflow so the result stays deterministic.
            return {
              'status': 'partial',
              'files': const <Map<String, String>>[],
              'skipped': {'entry_limit': 1},
            };
          }
          final basename = p.basename(entity.path);
          final relative = '$directory/$basename';
          if (basename.startsWith('.')) {
            skip('hidden_path');
            continue;
          }
          if (relative.length > 512 || !_safeResourcePath(relative)) {
            skip('invalid_path');
            continue;
          }
          final type = _type('$root/$relative');
          if (type == FileSystemEntityType.link) {
            skip('symbolic_link');
          } else if (type == FileSystemEntityType.file) {
            files.add({'kind': kind, 'path': relative});
          } else if (type == FileSystemEntityType.directory) {
            if (depth + 1 >= maxDepth) {
              skip('depth_limit');
            } else {
              pending.add((relative, kind, depth + 1));
            }
          } else {
            skip('unavailable_path');
          }
        }
      } on FileSystemException {
        skip('unreadable_directory');
      }
    }
    files.sort((a, b) => a['path']!.compareTo(b['path']!));
    return {
      'status': skipped.isEmpty ? 'complete' : 'partial',
      'files': files,
      'skipped': {
        for (final key in skipped.keys.toList()..sort()) key: skipped[key],
      },
    };
  }

  static final _unsafeResourceCharacters = RegExp(
    r'[\x7f-\x9f\u202a-\u202e\u2066-\u2069]',
  );

  static bool _safeResourcePath(String relative) {
    if (_unsafeResourceCharacters.hasMatch(relative)) return false;
    try {
      validateRelativePath(relative);
      return true;
    } on FormatException {
      return false;
    }
  }

  /// Validates all local manifests or the manifest for an exact skill name.
  List<Map<String, Object?>> validateSkills([String? name, String? version]) {
    if (name == null) {
      if (version != null) {
        throw const FormatException(
          'Supply a skill name with an exact version.',
        );
      }
      return listSkills();
    }
    return [inspectSkill(name, version: version)];
  }

  List<Map<String, Object?>> _listSkills({String? name}) {
    final paths = <String>{};

    void addManifest(String path, {bool required = false}) {
      // The manifest name must match its parent directory. Only directories
      // with the requested name can hold a valid definition of that skill.
      if (name != null && _skillDirectoryName(path) != name) return;
      if (_type(path) == FileSystemEntityType.file) {
        paths.add(path);
      } else if (required) {
        throw FormatException('Missing regular skill manifest at $path.');
      }
    }

    if (config.containsKey('skills')) {
      for (final path in _strings(config['skills'], 'skills')) {
        _checkRelative(path);
        final manifest = p.posix.basename(path) == 'SKILL.md'
            ? path
            : '$path/SKILL.md';
        addManifest(manifest, required: true);
      }
    } else {
      for (final directory in _defaultSkillRoots) {
        if (_type(directory) != FileSystemEntityType.directory) continue;
        addManifest('$directory/SKILL.md');
        for (final child in Directory(
          _resolve(directory),
        ).listSync(followLinks: false).whereType<Directory>()) {
          addManifest('$directory/${p.basename(child.path)}/SKILL.md');
        }
      }
    }
    final listed = <Map<String, Object?>>[];
    final seen = <String, String>{};
    for (final path in paths.toList()..sort()) {
      final skill = _readSkill(path);
      final skillName = skill['name'] as String;
      final existing = seen[skillName];
      if (existing != null) {
        throw FormatException(
          'Duplicate skill "$skillName" at $existing and $path.',
        );
      }
      seen[skillName] = path;
      listed.add(skill);
    }
    return listed;
  }

  static final _skillNamePattern = RegExp(
    r'^[\p{L}\p{N}]+(?:-[\p{L}\p{N}]+)*$',
    unicode: true,
  );

  /// Checks names supported by the local skill catalog.
  static bool isSkillName(String name) =>
      name.runes.length <= 64 &&
      name == name.toLowerCase() &&
      _skillNamePattern.hasMatch(name);

  static String _skillDirectoryName(String path) =>
      p.posix.basename(p.posix.dirname(path));

  ({String text, Digest? bodyDigest, Uint8List? contents})
  _readSkillFrontMatter(
    String path, {
    bool digestBody = false,
    bool captureFile = false,
  }) {
    if (_type(path) != FileSystemEntityType.file) {
      throw FormatException('Missing regular skill manifest at $path.');
    }
    const limit = 256 * 1024;
    const chunkSize = 4096;
    const carriageReturn = 0x0d;
    const lineFeed = 0x0a;
    const hyphen = 0x2d;
    final missing = FormatException('Missing YAML front matter in $path.');
    var bytes = Uint8List(chunkSize);
    var bytesRead = 0;
    var lineStart = 0;
    final file = File(_resolve(path)).openSync();
    try {
      while (true) {
        if (bytesRead == bytes.length) {
          bytes = Uint8List(min(bytes.length * 2, limit + 1))
            ..setRange(0, bytesRead, bytes);
        }
        final count = file.readIntoSync(
          bytes,
          bytesRead,
          min(bytesRead + chunkSize, bytes.length),
        );
        final end = bytesRead + count;
        final atEof = count == 0;
        final scanEnd = atEof ? end + 1 : end;
        // Scan for the delimiters before decoding any bytes that may be body
        // content. The final read can include part of the body in this chunk.
        for (var offset = bytesRead; offset < scanEnd; offset++) {
          if (!atEof && offset == limit) {
            throw FormatException(
              'YAML front matter in $path exceeds 256 KiB.',
            );
          }
          final byte = offset == end ? null : bytes[offset];
          if (byte == lineFeed &&
              offset > 0 &&
              bytes[offset - 1] == carriageReturn) {
            lineStart = offset + 1;
            continue;
          }
          if (byte != null && byte != lineFeed && byte != carriageReturn) {
            continue;
          }

          if (lineStart == 0) {
            final opening = _decodeSkillPrefix(bytes, offset, path);
            if (opening.replaceFirst('\uFEFF', '') != '---') throw missing;
          } else if (offset - lineStart == 3 &&
              bytes[lineStart] == hyphen &&
              bytes[lineStart + 1] == hyphen &&
              bytes[lineStart + 2] == hyphen) {
            final prefix = _decodeSkillPrefix(bytes, offset, path);
            final lines = const LineSplitter().convert(prefix);
            if (lines.length < 3) throw missing;
            final capture = captureFile
                ? _captureManifest(file, bytes, offset, atEof)
                : null;
            return (
              text: lines.sublist(1, lines.length - 1).join('\n'),
              bodyDigest: digestBody ? _digestSkillBody(file, offset) : null,
              contents: capture,
            );
          }
          lineStart = offset + 1;
        }
        if (atEof) {
          _decodeSkillPrefix(bytes, end, path);
          throw missing;
        }
        bytesRead = end;
      }
    } finally {
      file.closeSync();
    }
  }

  static Digest? _digestSkillBody(RandomAccessFile file, int offset) {
    try {
      final bytes = _readStableSlice(file, offset, _maxComparedFileBytes + 2);
      if (bytes == null) return null;
      var start = 0;
      if (bytes.firstOrNull == 0x0d) start++;
      if (start < bytes.length && bytes[start] == 0x0a) start++;
      return bytes.length - start > _maxComparedFileBytes
          ? null
          : sha256.convert(Uint8List.sublistView(bytes, start));
    } on FileSystemException {
      return null;
    }
  }

  static Uint8List _captureManifest(
    RandomAccessFile file,
    Uint8List observed,
    int offset,
    bool atEof,
  ) {
    final bytes = _readStableSlice(file, 0, _maxComparedFileBytes);
    const invalid = FormatException(
      'Skill manifest exceeds the bundle limit or changed during capture.',
    );
    final observedLength = offset + (atEof ? 0 : 1);
    if (bytes == null ||
        bytes.length < observedLength ||
        atEof && bytes.length != offset) {
      throw invalid;
    }
    for (var i = 0; i < observedLength; i++) {
      if (bytes[i] != observed[i]) throw invalid;
    }
    return bytes;
  }

  static Uint8List? _readStableSlice(
    RandomAccessFile file,
    int offset,
    int maximum,
  ) {
    final length = file.lengthSync();
    final remaining = length - offset;
    if (remaining < 0 || remaining > maximum) return null;
    file.setPositionSync(offset);
    final bytes = file.readSync(remaining);
    return bytes.length == remaining &&
            file.lengthSync() == length &&
            file.readByteSync() == -1
        ? bytes
        : null;
  }

  static String _decodeSkillPrefix(Uint8List bytes, int end, String path) {
    try {
      return utf8.decode(Uint8List.sublistView(bytes, 0, end));
    } on FormatException {
      throw FormatException('Skill manifest at $path must use UTF-8.');
    }
  }

  Map<String, Object?> _readSkill(String path) =>
      _skillMetadata(path, _readSkillFrontMatter(path).text);

  Map<String, Object?> _skillMetadata(String path, String frontMatter) {
    final Map<dynamic, dynamic> fields;
    try {
      final value = loadYaml(frontMatter);
      if (value is! Map) {
        throw FormatException('Expected a YAML mapping in $path.');
      }
      fields = value;
    } on YamlException catch (error) {
      final location = error.span?.start;
      final position = location == null
          ? ''
          : ' at line ${location.line + 2}, column ${location.column + 1}';
      throw FormatException('Invalid YAML in $path$position.');
    }

    final name = _text(fields['name'], 'name in $path');
    final description = _text(fields['description'], 'description in $path');
    if (!isSkillName(name) || name != _skillDirectoryName(path)) {
      throw FormatException(
        'Skill name in $path must match its directory and use up to 64 '
        'lowercase letters, digits, or single hyphens.',
      );
    }
    if (description.runes.length > 1024) {
      throw FormatException(
        'Skill description in $path exceeds 1024 characters.',
      );
    }
    final result = <String, Object?>{
      'name': name,
      'description': description,
      'path': path,
    };
    for (final key in ['license', 'compatibility', 'allowed-tools']) {
      if (fields.containsKey(key)) {
        final value = fields[key];
        if (value is! String) {
          throw FormatException('$key in $path must be a string.');
        }
        if (key == 'compatibility' && value.runes.length > 500) {
          throw FormatException(
            'Compatibility in $path exceeds 500 characters.',
          );
        }
        result[key] = value;
      }
    }
    if (fields.containsKey('metadata')) {
      final metadata = fields['metadata'];
      if (metadata is! Map ||
          metadata.entries.any(
            (entry) => entry.key is! String || entry.value is! String,
          )) {
        throw FormatException('metadata in $path must be a string mapping.');
      }
      result['metadata'] = Map<String, String>.from(metadata);
    }
    final pathParts = path.split('/');
    if (pathParts.length == 5 && path.startsWith('$_managedStorage/')) {
      final attributes = result['metadata'] as Map<String, String>?;
      final version = _managedVersion(attributes?['version']);
      if (path != '${_managedDirectory(name, version)}/SKILL.md') {
        throw const FormatException(
          'Installed skill metadata.version does not match its catalog path.',
        );
      }
      result['version'] = version;
    }
    return result;
  }

  /// Returns validated entries from the project's top-level rules list.
  List<Map<String, Object?>> listRules() => [
    for (final rule in _rules()) rule.details,
  ];

  /// Returns the validated definition of a rule with the exact, case-sensitive
  /// [id]. Inspection does not evaluate the rule.
  Map<String, Object?> inspectRule(String id) => _findRule(id).details;

  /// Reports the existing evaluator's evidence for one exact rule.
  Map<String, Object?> explainRule(String id) {
    final rule = _findRule(id);
    final findings = _evaluate(rule);
    final statuses = {for (final finding in findings) finding['status']};
    return {
      'rule': rule.details,
      'evaluation': statuses.contains('failed')
          ? 'failed'
          : statuses.length == 1 && statuses.contains('passed')
          ? 'passed'
          : 'pending',
      'findings': findings,
    };
  }

  _Rule _findRule(String id) {
    _checkRuleId(id);
    final rules = _rules(onlyId: id);
    if (rules.isEmpty) {
      throw FormatException(
        'Unknown rule "$id". Run devkit rule list to see available IDs.',
      );
    }
    return rules.single;
  }

  /// Checks exact rule references without evaluating or revealing their rules.
  Map<String, String> ruleReferenceStatuses(List<String> ids) {
    final results = <String, String>{};
    final candidates = <String, List<Map<Object?, Object?>>>{};
    for (final id in ids) {
      if (_ruleIdPattern.hasMatch(id)) {
        candidates[id] = [];
      } else {
        results[id] = 'invalid_scope';
      }
    }
    if (candidates.isEmpty) return results;
    try {
      for (final entry in _ruleEntries()) {
        candidates[entry['id']]?.add(entry);
      }
    } on FormatException {
      return {
        ...results,
        for (final id in candidates.keys) id: 'invalid_record',
      };
    }
    for (final entry in candidates.entries) {
      try {
        results[entry.key] = _parseRules(entry.value).isEmpty
            ? 'missing'
            : 'resolved';
      } on FormatException {
        results[entry.key] = 'invalid_record';
      }
    }
    return results;
  }

  /// Evaluates deterministic rules and reports unresolved review requirements.
  /// With Git evidence, file-based checks inspect only changed paths.
  List<Map<String, Object?>> validate({GitChangeSet? changes}) => [
    for (final rule in _rules()) ..._evaluate(rule, changes: changes),
  ];

  static final _ruleIdPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');
  static final _inheritanceTypeName = RegExp(
    r'^[A-Za-z_$][A-Za-z_0-9$]*(?:\.[A-Za-z_$][A-Za-z_0-9$]*)?(?![\s\S])',
  );
  static final _importControlCharacters = RegExp(r'[\x00-\x1f]');

  /// Names the supported options of a validated deterministic rule.
  static Set<String> validatorOptions(String validator) => switch (validator) {
    'file_name_pattern' => const {'pattern', 'regex', 'target'},
    'required_paths' ||
    'forbidden_paths' ||
    'protected_paths' => const {'paths'},
    'forbidden_imports' ||
    'forbidden_exports' => const {'uris', 'uri_prefixes'},
    'forbidden_inheritance' => const {'types'},
    _ => const {},
  };

  /// Checks identifiers supported by local rule definitions.
  static bool isRuleId(String id) => _ruleIdPattern.stringMatch(id) == id;

  static void _checkRuleId(String id) {
    if (!isRuleId(id)) {
      throw FormatException('Invalid rule identifier "$id".');
    }
  }

  List<_Rule> _rules({String? onlyId}) => _parseRules(
    _ruleEntries().where((entry) => onlyId == null || entry['id'] == onlyId),
  );

  Iterable<Map<Object?, Object?>> _ruleEntries() sync* {
    final entries = config.containsKey('rules')
        ? config['rules']
        : const <Object?>[];
    if (entries is! List) throw const FormatException('rules must be a list.');
    for (final entry in entries) {
      if (entry is! Map<Object?, Object?>) {
        throw const FormatException('Each rule must be a mapping.');
      }
      yield entry;
    }
  }

  List<_Rule> _parseRules(Iterable<Map<Object?, Object?>> entries) {
    final seen = <String>{};
    final rules = <_Rule>[];
    for (final entry in entries) {
      final id = _text(entry['id'], 'rule id');
      _checkRuleId(id);
      if (!seen.add(id)) {
        throw FormatException('Duplicate rule identifier $id.');
      }
      final severity = _text(entry['severity'], '$id severity');
      if (!const {'error', 'warning', 'info'}.contains(severity)) {
        throw FormatException('Unsupported severity for rule $id.');
      }
      final enforcement = _text(entry['enforcement'], '$id enforcement');
      if (!const {
        'deterministic',
        'semantic',
        'behavioral',
        'manual',
      }.contains(enforcement)) {
        throw FormatException('Unsupported enforcement for rule $id.');
      }
      final scope = _globList(entry, 'scope', id);
      if (entry.containsKey('scope') && scope.isEmpty) {
        throw FormatException('$id scope must specify at least one path.');
      }
      final exceptions = _globList(entry, 'exceptions', id, matchOnly: true);
      final details = <String, Object?>{
        'id': id,
        'severity': severity,
        'enforcement': enforcement,
        if (entry.containsKey('description'))
          'description': _text(entry['description'], '$id description'),
        if (scope.isNotEmpty) 'scope': [for (final glob in scope) glob.pattern],
        if (exceptions.isNotEmpty)
          'exceptions': [for (final glob in exceptions) glob.pattern],
      };

      if (enforcement != 'deterministic') {
        rules.add(_Rule(details, scope, exceptions));
        continue;
      }

      final validator = _text(entry['validator'], '$id validator');
      final options = entry['config'];
      if (options is! Map) {
        throw FormatException('$id config must be a mapping.');
      }
      details['validator'] = validator;
      switch (validator) {
        case 'file_name_pattern':
          final pattern = options['pattern'];
          final regex = options['regex'];
          if ((pattern == null) == (regex == null)) {
            throw FormatException(
              '$id requires exactly one of pattern or regex.',
            );
          }
          final source = pattern == null
              ? _text(regex, '$id regex')
              : _text(pattern, '$id pattern')
                    .split('{name}')
                    .map(RegExp.escape)
                    .join(r'[a-z][a-z0-9]*(?:_[a-z0-9]+)*');
          final target = options.containsKey('target')
              ? _text(options['target'], '$id target')
              : null;
          details['config'] = {
            if (pattern != null) 'pattern': pattern,
            if (regex != null) 'regex': regex,
            if (target != null) 'target': target,
          };
          try {
            rules.add(
              _Rule(
                details,
                scope,
                exceptions,
                namePattern: RegExp('(?:$source)(?![\\s\\S])'),
                target: target,
              ),
            );
          } on FormatException catch (error) {
            throw FormatException(
              'Invalid file name expression in $id: ${error.message}',
            );
          }
        case 'required_paths':
        case 'forbidden_paths':
        case 'protected_paths':
          final paths = _globList(options, 'paths', id, required: true);
          details['config'] = {
            'paths': [for (final glob in paths) glob.pattern],
          };
          rules.add(_Rule(details, scope, exceptions, paths: paths));
        case 'forbidden_imports':
        case 'forbidden_exports':
          if (options.isEmpty ||
              options.keys.any(
                (key) => !validatorOptions(validator).contains(key),
              )) {
            throw FormatException(
              '$id requires URI selectors in uris or uri_prefixes.',
            );
          }
          final selectors = {
            for (final key in validatorOptions(validator))
              if (options.containsKey(key))
                key: _importSelectors(options[key], '$id $key'),
          };
          details['config'] = selectors;
          rules.add(
            _Rule(
              details,
              scope,
              exceptions,
              forbiddenUris: selectors['uris']?.toSet() ?? const {},
              forbiddenUriPrefixes: selectors['uri_prefixes'] ?? const [],
            ),
          );
        case 'forbidden_inheritance':
          final types = _strings(options['types'], '$id types');
          if (options.length != 1 ||
              types.isEmpty ||
              types.toSet().length != types.length ||
              !types.every(_inheritanceTypeName.hasMatch)) {
            throw FormatException(
              '$id requires distinct Dart type names with an optional prefix.',
            );
          }
          details['config'] = {'types': types};
          rules.add(
            _Rule(details, scope, exceptions, forbiddenTypes: types.toSet()),
          );
        default:
          throw FormatException(
            'Unsupported deterministic validator "$validator" in $id.',
          );
      }
    }
    return rules;
  }

  List<Map<String, Object?>> _evaluate(_Rule rule, {GitChangeSet? changes}) {
    final enforcement = rule.details['enforcement'];
    if (enforcement != 'deterministic') {
      return [rule.finding('pending', 'Requires $enforcement evidence.')];
    }

    switch (rule.details['validator']) {
      case 'protected_paths':
        if (changes == null) {
          return [
            rule.finding('pending', 'Requires a change set or baseline.'),
          ];
        }
        final matches = _changedMatches(changes.paths, rule, rule.paths);
        return matches.isEmpty
            ? _noChangedMatches(
                rule,
                changes,
                'No protected paths changed in scope.',
                'passed',
              )
            : [
                for (final path in matches)
                  rule.finding('failed', 'Protected path changed.', path: path),
              ];
      case 'forbidden_imports':
        return _evaluateForbiddenUris(rule, DartDirectiveKind.imports, changes);
      case 'forbidden_exports':
        return _evaluateForbiddenUris(rule, DartDirectiveKind.exports, changes);
      case 'forbidden_inheritance':
        return _evaluateDartSourceRule(
          rule,
          changes,
          'inheritance declarations',
          (source) => checkForbiddenInheritance(source, rule.forbiddenTypes),
        );
      case 'file_name_pattern':
        if (rule.scope.isEmpty && rule.target != null) {
          return [
            rule.finding(
              'pending',
              'Define the file scope for target "${rule.target}".',
            ),
          ];
        }
        final source = rule.scope.isEmpty
            ? [_glob('lib/**/*.dart')]
            : rule.scope;
        final candidates = changes != null
            ? _changedMatches(changes.currentPaths, rule, source)
                  .where((path) => _type(path) == FileSystemEntityType.file)
                  .toList()
            : ({
                for (final scope in source)
                  for (final entry in _matchingPaths(scope).entries)
                    if (entry.value == FileSystemEntityType.file &&
                        rule.includes(entry.key))
                      entry.key,
              }.toList()..sort());
        if (candidates.isEmpty) {
          if (changes != null) {
            return _noChangedMatches(
              rule,
              changes,
              'No changed regular files matched the rule scope.',
              'not_applicable',
            );
          }
          return [
            rule.finding('pending', 'No regular files matched the rule scope.'),
          ];
        }
        final expression = rule.namePattern!;
        final findings = <Map<String, Object?>>[];
        for (final path in candidates) {
          final fileName = p.posix.basename(path);
          if (expression.matchAsPrefix(fileName)?.end != fileName.length) {
            findings.add(
              rule.finding(
                'failed',
                'File name does not match the rule.',
                path: path,
              ),
            );
          }
        }
        if (changes?.status == 'partial') {
          findings.add(
            rule.finding('pending', 'The Git change inventory is incomplete.'),
          );
        }
        return findings.isEmpty
            ? [
                rule.finding(
                  'passed',
                  'Matched file names for ${candidates.length} file(s).',
                ),
              ]
            : findings;
      case 'required_paths':
        final findings = <Map<String, Object?>>[];
        var checked = 0;
        for (final selector in rule.paths) {
          if (!_wildcard.hasMatch(selector.pattern) &&
              !rule.includes(selector.pattern)) {
            continue;
          }
          checked++;
          final exists = _matchingPaths(selector).entries.any(
            (entry) =>
                (entry.value == FileSystemEntityType.file ||
                    entry.value == FileSystemEntityType.directory) &&
                rule.includes(entry.key),
          );
          if (!exists) {
            findings.add(
              rule.finding(
                'failed',
                'No regular file or directory matches the required path.',
                path: selector.pattern,
              ),
            );
          }
        }
        if (checked == 0) {
          return [
            rule.finding(
              'pending',
              'All required paths are outside the rule scope.',
            ),
          ];
        }
        return findings.isEmpty
            ? [rule.finding('passed', 'Found all $checked required path(s).')]
            : findings;
      case 'forbidden_paths':
        final matches = changes != null
            ? _changedMatches(changes.currentPaths, rule, rule.paths)
                  .where((path) => _type(path) != FileSystemEntityType.notFound)
                  .toList()
            : ({
                for (final selector in rule.paths)
                  ..._matchingPaths(selector).keys.where(rule.includes),
              }.toList()..sort());
        if (matches.isNotEmpty) {
          return [
            for (final path in matches)
              rule.finding('failed', 'Forbidden path exists.', path: path),
          ];
        }
        return changes == null
            ? [rule.finding('passed', 'No forbidden paths found in scope.')]
            : _noChangedMatches(
                rule,
                changes,
                'No changed paths matched the forbidden selectors.',
                'not_applicable',
              );
      default:
        throw StateError('A rule was evaluated before validator parsing.');
    }
  }

  List<String> _changedMatches(
    Set<String> paths,
    _Rule rule,
    List<Glob> selectors,
  ) =>
      paths
          .where(
            (path) =>
                rule.includes(path) &&
                selectors.any((selector) => selector.matches(path)),
          )
          .toList()
        ..sort();

  List<Map<String, Object?>> _noChangedMatches(
    _Rule rule,
    GitChangeSet changes,
    String message,
    String status,
  ) => [
    changes.status == 'available'
        ? rule.finding(status, message)
        : rule.finding('pending', 'The Git change inventory is incomplete.'),
  ];

  List<Map<String, Object?>> _evaluateForbiddenUris(
    _Rule rule,
    DartDirectiveKind kind,
    GitChangeSet? changes,
  ) => _evaluateDartSourceRule(
    rule,
    changes,
    '${kind.label}s',
    (source) => checkForbiddenUris(
      source,
      kind,
      rule.forbiddenUris,
      rule.forbiddenUriPrefixes,
    ),
  );

  List<Map<String, Object?>> _evaluateDartSourceRule(
    _Rule rule,
    GitChangeSet? changes,
    String checkedSubject,
    List<DartSourceFinding> Function(File) check,
  ) {
    const maxSources = 512;
    final scopes = rule.scope.isEmpty ? [_glob('lib/**/*.dart')] : rule.scope;
    final List<String> sources;
    try {
      final paths = changes == null
          ? {
              for (final scope in scopes)
                if (_wildcard.hasMatch(scope.pattern))
                  ..._matchingPaths(scope).keys.where(rule.includes)
                else if (rule.includes(scope.pattern))
                  scope.pattern,
            }
          : _changedMatches(changes.currentPaths, rule, scopes);
      sources = paths.where((path) => path.endsWith('.dart')).toList()..sort();
    } on FileSystemException {
      return [
        rule.finding('pending', 'Could not inventory the Dart source scope.'),
      ];
    }
    if (sources.isEmpty) {
      if (changes != null) {
        return _noChangedMatches(
          rule,
          changes,
          'No changed Dart files matched the rule scope.',
          'not_applicable',
        );
      }
      return [
        rule.finding('pending', 'No Dart source files matched the rule scope.'),
      ];
    }
    final findings = <Map<String, Object?>>[
      if (changes?.status == 'partial')
        rule.finding('pending', 'The Git change inventory is incomplete.'),
      if (sources.length > maxSources)
        rule.finding(
          'pending',
          'The Dart source scope exceeds $maxSources files.',
        ),
      for (final path in sources.take(maxSources))
        if (_type(path) != FileSystemEntityType.file)
          rule.finding(
            'pending',
            'Dart source is unavailable or unsafe.',
            path: path,
          )
        else
          for (final result in check(File(_resolve(path))))
            rule.finding(
              result.status,
              result.message,
              path: path,
              line: result.line,
            ),
    ];
    return findings.isEmpty
        ? [
            rule.finding(
              'passed',
              'Checked $checkedSubject in ${sources.length} Dart file(s).',
            ),
          ]
        : findings;
  }

  static final _wildcard = RegExp(r'[*?\[{]');

  // Traverse only the literal prefix of a configured path selector. Enumerate
  // without following links so a rule cannot inspect an external directory.
  Map<String, FileSystemEntityType> _matchingPaths(Glob selector) {
    final segments = selector.pattern.split('/');
    final wildcard = segments.indexWhere(_wildcard.hasMatch);
    if (wildcard < 0) {
      final type = _type(selector.pattern);
      return type == FileSystemEntityType.notFound
          ? {}
          : {selector.pattern: type};
    }
    final prefix = segments.take(wildcard).join('/');
    if (prefix.isNotEmpty && _type(prefix) != FileSystemEntityType.directory) {
      return {};
    }
    final maxDepth = segments.length - wildcard;
    final recursive = segments
        .skip(wildcard)
        .any((segment) => segment.contains('**'));
    final directories = <(String, int)>[(prefix, 0)];
    final matches = <String, FileSystemEntityType>{};
    while (directories.isNotEmpty) {
      final (parent, depth) = directories.removeLast();
      if (parent.isNotEmpty &&
          _type(parent) != FileSystemEntityType.directory) {
        continue;
      }
      for (final entity in Directory(
        _resolve(parent),
      ).listSync(followLinks: false)) {
        final basename = p.basename(entity.path);
        final path = parent.isEmpty ? basename : '$parent/$basename';
        final type = FileSystemEntity.typeSync(entity.path, followLinks: false);
        if (type == FileSystemEntityType.notFound) continue;
        if (selector.matches(path)) matches[path] = type;
        if (type == FileSystemEntityType.directory &&
            (recursive || depth + 1 < maxDepth)) {
          directories.add((path, depth + 1));
        }
      }
    }
    return matches;
  }

  String _resolve(String relative) =>
      relative.isEmpty ? _root : p.joinAll([_root, ...relative.split('/')]);

  FileSystemEntityType _type(String relative) {
    var current = _root;
    var type = FileSystemEntityType.directory;
    final segments = relative.split('/');
    for (var i = 0; i < segments.length; i++) {
      current = p.join(current, segments[i]);
      type = FileSystemEntity.typeSync(current, followLinks: false);
      if (i < segments.length - 1 && type != FileSystemEntityType.directory) {
        return FileSystemEntityType.notFound;
      }
    }
    return type;
  }

  static String _text(Object? value, String field) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$field must be a non-empty string.');
    }
    return value;
  }

  static List<String> _strings(Object? value, String field) {
    if (value is! List) throw FormatException('$field must be a list.');
    return [for (final item in value) _text(item, field)];
  }

  static List<String> _importSelectors(Object? value, String field) {
    final selectors = _strings(value, field);
    if (selectors.isEmpty ||
        selectors.toSet().length != selectors.length ||
        selectors.any(
          (value) =>
              value != value.trim() || _importControlCharacters.hasMatch(value),
        )) {
      throw FormatException('$field requires distinct, nonempty URI strings.');
    }
    return selectors;
  }

  static List<Glob> _globList(
    Map<dynamic, dynamic> fields,
    String field,
    String id, {
    bool required = false,
    bool matchOnly = false,
  }) {
    if (!required && !fields.containsKey(field)) return [];
    final patterns = _strings(fields[field], '$id $field');
    if (required && patterns.isEmpty) {
      throw FormatException('$id $field must specify at least one path.');
    }
    return [
      for (final pattern in patterns) _glob(pattern, matchOnly: matchOnly),
    ];
  }

  static Glob _glob(String pattern, {bool matchOnly = false}) {
    _checkRelative(pattern);
    final segments = pattern.split('/');
    if (!matchOnly &&
        _wildcard.hasMatch(segments.first) &&
        (segments.length > 1 || segments.first.contains('**'))) {
      throw FormatException(
        'Recursive path selectors require a project directory: $pattern.',
      );
    }
    return Glob(pattern, context: p.posix);
  }

  static void _checkRelative(String value) {
    if (value.contains(RegExp(r'[:\\\x00]')) ||
        value
            .split('/')
            .any(
              (segment) =>
                  segment.isEmpty ||
                  segment.endsWith(' ') ||
                  segment.endsWith('.'),
            )) {
      throw FormatException(
        'Expected a normalized project-relative path: $value.',
      );
    }
  }
}

class _Rule {
  const _Rule(
    this.details,
    this.scope,
    this.exceptions, {
    this.paths = const [],
    this.forbiddenUris = const {},
    this.forbiddenUriPrefixes = const [],
    this.forbiddenTypes = const {},
    this.namePattern,
    this.target,
  });

  final Map<String, Object?> details;
  final List<Glob> scope;
  final List<Glob> exceptions;
  final List<Glob> paths;
  final Set<String> forbiddenUris;
  final List<String> forbiddenUriPrefixes;
  final Set<String> forbiddenTypes;
  final RegExp? namePattern;
  final String? target;

  bool includes(String path) =>
      (scope.isEmpty || scope.any((glob) => glob.matches(path))) &&
      !exceptions.any((glob) => glob.matches(path));

  Map<String, Object?> finding(
    String status,
    String evidence, {
    String? path,
    int? line,
  }) => {
    'id': details['id'],
    'severity': details['severity'],
    'status': status,
    'evidence': evidence,
    if (path != null) 'path': path,
    if (line != null) 'line': line,
  };
}
