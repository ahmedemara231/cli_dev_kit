import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'project.dart';
import 'windows_file_identity.dart';

typedef _Entry = ({
  int device,
  int inode,
  int mode,
  int owner,
  int group,
  int links,
});

/// A failed local replacement with optional private recovery evidence.
final class ConfigEditWriteFailure implements Exception {
  const ConfigEditWriteFailure(this.reason, {this.backupPath});

  final String reason;
  final String? backupPath;

  @override
  String toString() => reason;
}

/// Replaces a reviewed project record using a native replacement and backup.
final class ConfigEditWriter {
  ConfigEditWriter(this.project)
    : _target = configurationFile,
      _storage = storagePath;

  ConfigEditWriter.forFeature(this.project, String scope, String name)
    : _target = '.devkit/features/$scope/$name.yaml',
      _storage = featureStoragePath;

  ConfigEditWriter.forLocalization(this.project, String template)
    : _target = template,
      _storage = '.devkit/l10n-edits';

  final Project project;
  final String _target;
  final String _storage;

  String get _lock => '$_storage/edit.lock';
  String get _ignore => '$_storage/.gitignore';
  String? get _targetParent {
    final parent = p.posix.dirname(_target);
    return parent == '.' ? null : parent;
  }

  static bool get isSupported =>
      Platform.isLinux || Platform.isMacOS || Platform.isWindows;

  static const storagePath = '.devkit/config-edits';
  static const lockPath = '$storagePath/edit.lock';
  static const featureStoragePath = '.devkit/feature-edits';
  static const _ignoreBytes = [42, 10];
  static const _regularType = 0x8000;
  static const _directoryType = 0x4000;
  static const _ownerOnlyDirectory = 0x1c0; // POSIX 0700.
  static const _unsafe = ConfigEditWriteFailure(
    'Configuration edit storage or file metadata is unsafe.',
  );
  static const _unavailable = ConfigEditWriteFailure(
    'Could not prepare or verify the configuration replacement.',
  );
  static const _busy = ConfigEditWriteFailure(
    'Another configuration edit holds the project lock, or locking is unavailable.',
  );
  static final _held = <String>{};

  Future<String> replace({
    required List<int> originalBytes,
    required List<int> candidateBytes,
    required List<String> Function() recheck,
    void Function(String backup)? onStaged,
  }) async {
    if (!isSupported) {
      throw const ConfigEditWriteFailure(
        'Configuration replacement requires Linux, macOS or Windows.',
      );
    }
    final original = _boundedCopy(originalBytes);
    final candidate = _boundedCopy(candidateBytes);
    _checkProtections(recheck());

    try {
      if (Platform.isWindows) {
        return _replaceOnWindows(original, candidate, recheck, onStaged);
      }
      final owner = int.tryParse(_utility('id', ['-u']).trim());
      if (owner == null) throw _unavailable;
      _prepareStorage(owner);
      final entry = _reserve(_lock, owner).entry;
      return _withLock(() {
        if (!_sameEntry(entry, _entry(_lock, _regularType))) throw _unsafe;
        _checkProtections(recheck());
        _ensureIgnore(owner);
        return _publish(original, candidate, owner, recheck, onStaged);
      });
    } on FileSystemException {
      throw _unavailable;
    }
  }

  String _withLock(String Function() publish) {
    final lock = _path(_lock);
    if (!_held.add(lock)) throw _busy;
    RandomAccessFile? handle;
    try {
      handle = File(lock).openSync(mode: FileMode.append);
      try {
        handle.lockSync(FileLock.exclusive);
      } on FileSystemException {
        throw _busy;
      }
      return publish();
    } finally {
      try {
        handle?.closeSync();
      } on FileSystemException {
        // The OS releases the descriptor lock on close or process exit.
      } finally {
        _held.remove(lock);
      }
    }
  }

  String _replaceOnWindows(
    List<int> original,
    List<int> candidate,
    List<String> Function() recheck,
    void Function(String backup)? onStaged,
  ) {
    final target = _path(_target);
    final parent = _targetParent;
    final parentId = parent == null
        ? null
        : readWindowsFileIdentity(_path(parent), isDirectory: true);
    final baselinePermissions = readWindowsConfigPermissions(target);
    final storage = WindowsPrivateConfigStorage();
    final state = _path('.devkit');
    Directory(state).createSync();
    final stateId = readWindowsFileIdentity(state, isDirectory: true);
    final privatePath = _path(_storage);
    if (_type(privatePath) == FileSystemEntityType.notFound) {
      try {
        storage.createDirectory(privatePath);
      } on FileSystemException {
        // Another writer may have created the directory first.
        if (_type(privatePath) != FileSystemEntityType.directory) rethrow;
      }
    }
    final storageId = storage.verify(privatePath, isDirectory: true);
    final (entry: lockId, created: _) = _reserveWindows(_lock, storage);
    return _withLock(() {
      if (storage.verify(_path(_lock), isDirectory: false) != lockId) {
        throw _unsafe;
      }
      _checkProtections(recheck());
      final (entry: ignoreId, created: created) = _reserveWindows(
        _ignore,
        storage,
      );
      if (created) _write(_ignore, _ignoreBytes);
      _verifyBytes(_ignore, _ignoreBytes);
      if (storage.verify(_path(_ignore), isDirectory: false) != ignoreId) {
        throw _unsafe;
      }

      final active = readWindowsFileIdentity(target, isDirectory: false);
      if (active.volume != storageId.volume) throw _unsafe;
      _verifyBytes(_target, original);
      final generator = Random.secure();
      final suffix = List.generate(
        16,
        (_) => generator.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final operation = '$_storage/edit-$suffix';
      final operationPath = _path(operation);
      storage.createDirectory(operationPath);
      final operationId = storage.verify(operationPath, isDirectory: true);
      final backup = '$operation/backup.yaml';
      final staged = '$operation/replacement.yaml';
      WindowsFileIdentity? backupId;
      WindowsFileIdentity? stagedId;
      var attempted = false;
      try {
        storage.createFile(_path(backup));
        backupId = storage.verify(_path(backup), isDirectory: false);
        _write(backup, original);
        final stagedPath = _path(staged);
        storage.createFile(stagedPath);
        stagedId = storage.verify(stagedPath, isDirectory: false);
        _write(staged, candidate);
        onStaged?.call(backup);
        _checkProtections(recheck());
        if (readWindowsFileIdentity(state, isDirectory: true) != stateId ||
            storage.verify(privatePath, isDirectory: true) != storageId ||
            storage.verify(operationPath, isDirectory: true) != operationId ||
            storage.verify(_path(_lock), isDirectory: false) != lockId ||
            (parent != null &&
                readWindowsFileIdentity(_path(parent), isDirectory: true) !=
                    parentId) ||
            readWindowsFileIdentity(target, isDirectory: false) != active ||
            readWindowsConfigPermissions(target) != baselinePermissions) {
          throw _unsafe;
        }
        _verifyBytes(_target, original);
        _verifyBytes(backup, original);
        _verifyBytes(staged, candidate);
        if (storage.verify(_path(backup), isDirectory: false) != backupId ||
            storage.verify(_path(staged), isDirectory: false) != stagedId ||
            stagedId.volume != active.volume) {
          throw _unsafe;
        }

        replaceWindowsConfigFile(
          target,
          stagedPath,
          activeId: active,
          stagedId: stagedId,
          permissions: baselinePermissions,
          publishing: () => attempted = true,
        );
        _verifyBytes(_target, candidate);
        if (readWindowsFileIdentity(target, isDirectory: false) != stagedId) {
          throw const ConfigEditWriteFailure(
            'Could not verify the published Windows configuration identity.',
          );
        }
        if (readWindowsConfigPermissions(target) != baselinePermissions) {
          throw const ConfigEditWriteFailure(
            'Could not verify the published Windows configuration permissions.',
          );
        }
        return backup;
      } on ConfigEditWriteFailure catch (error) {
        if (!attempted) rethrow;
        throw ConfigEditWriteFailure(error.reason, backupPath: backup);
      } on FileSystemException catch (error) {
        throw ConfigEditWriteFailure(
          error is WindowsConfigPublishFailure
              ? error.message
              : _unavailable.reason,
          backupPath: attempted ? backup : null,
        );
      } finally {
        try {
          if (storage.verify(operationPath, isDirectory: true) == operationId) {
            _removeWindowsOwned(staged, stagedId, storage);
            if (!attempted) {
              _removeWindowsOwned(backup, backupId, storage);
              Directory(operationPath).deleteSync();
            }
          }
        } on FileSystemException {
          // Retain anything whose ownership or ACL cannot be established.
        }
      }
    });
  }

  ({WindowsFileIdentity entry, bool created}) _reserveWindows(
    String relative,
    WindowsPrivateConfigStorage storage,
  ) {
    final path = _path(relative);
    var created = false;
    if (_type(path) == FileSystemEntityType.notFound) {
      try {
        storage.createFile(path);
        created = true;
      } on FileSystemException {
        if (_type(path) != FileSystemEntityType.file) rethrow;
      }
    }
    return (entry: storage.verify(path, isDirectory: false), created: created);
  }

  void _removeWindowsOwned(
    String relative,
    WindowsFileIdentity? entry,
    WindowsPrivateConfigStorage storage,
  ) {
    if (entry == null) return;
    try {
      final path = _path(relative);
      if (storage.verify(path, isDirectory: false) == entry) {
        File(path).deleteSync();
      }
    } on FileSystemException {
      // Never delete an entry whose identity or privacy is uncertain.
    } on ConfigEditWriteFailure {
      // The entry no longer resolves within its expected scope.
    }
  }

  static Uint8List _boundedCopy(List<int> bytes) {
    if (bytes.length > maxProjectDocumentBytes ||
        bytes.any((value) => value < 0 || value > 255)) {
      throw const ConfigEditWriteFailure(
        'Configuration replacement exceeds its byte limit or contains invalid bytes.',
      );
    }
    return Uint8List.fromList(bytes);
  }

  void _prepareStorage(int owner) {
    Directory(_path('.devkit')).createSync();
    final storage = _path(_storage);
    if (_type(storage) == FileSystemEntityType.notFound) {
      try {
        _utility('mkdir', [
          if (Platform.isMacOS) ...['-m', '0700'] else ...['--mode=0700', '--'],
          storage,
        ]);
      } on ConfigEditWriteFailure {
        // A cooperating process may have reserved the directory first.
        if (_type(storage) != FileSystemEntityType.directory) rethrow;
      }
    }
    _privateDirectory(_storage, owner);
  }

  void _ensureIgnore(int owner) {
    final (entry: entry, created: created) = _reserve(_ignore, owner);
    if (created) _write(_ignore, _ignoreBytes);
    _verify(_ignore, _ignoreBytes, entry);
  }

  String _publish(
    List<int> original,
    List<int> candidate,
    int owner,
    List<String> Function() recheck,
    void Function(String backup)? onStaged,
  ) {
    final active = _entry(_target, _regularType);
    final parent = _targetParent;
    final parentEntry = parent == null ? null : _entry(parent, _directoryType);
    _verify(_target, original, active);
    _privateDirectory(_storage, owner);
    final directory = Directory(_path(_storage)).createTempSync('edit-');
    final relative = '$_storage/${p.basename(directory.path)}';
    final operation = _privateDirectory(relative, owner);
    final backup = '$relative/backup.yaml';
    final staged = '$relative/replacement.yaml';
    _Entry? backupEntry;
    _Entry? stagedEntry;
    var attempted = false;
    try {
      if (operation.device != active.device) throw _unsafe;
      backupEntry = _createStagingFile(backup);
      _write(backup, original);
      final backupMetadata = _preserveMetadata(backup, backupEntry, active);
      stagedEntry = _createStagingFile(staged);
      _write(staged, candidate);
      final stagedMetadata = _preserveMetadata(staged, stagedEntry, active);

      final target = _path(_target);
      final replacement = _path(staged);
      onStaged?.call(backup);
      _checkProtections(recheck());
      if (_entry(_target, _regularType) != active ||
          (parent != null && _entry(parent, _directoryType) != parentEntry)) {
        throw _unsafe;
      }
      final currentOperation = _privateDirectory(relative, owner);
      if (!_sameEntry(currentOperation, operation) ||
          currentOperation.group != operation.group) {
        throw _unsafe;
      }
      if (stagedMetadata.device != active.device) throw _unsafe;
      _verify(backup, original, backupMetadata);
      _verify(staged, candidate, stagedMetadata);

      attempted = true;
      File(replacement).renameSync(target);
      _verify(_target, candidate, stagedMetadata);
      return backup;
    } on ConfigEditWriteFailure catch (error) {
      if (!attempted) rethrow;
      throw ConfigEditWriteFailure(error.reason, backupPath: backup);
    } on FileSystemException {
      throw ConfigEditWriteFailure(
        _unavailable.reason,
        backupPath: attempted ? backup : null,
      );
    } finally {
      if (_ownsDirectory(relative, operation)) {
        _removeOwned(staged, stagedEntry);
        if (!attempted) {
          _removeOwned(backup, backupEntry);
          try {
            Directory(_path(relative)).deleteSync();
          } on FileSystemException {
            // Keep anything whose ownership could not be established.
          } on ConfigEditWriteFailure {
            // The original directory is no longer available by its safe path.
          }
        }
      }
    }
  }

  _Entry _createStagingFile(String relative) {
    File(_path(relative)).createSync(exclusive: true);
    return _entry(relative, _regularType);
  }

  _Entry _preserveMetadata(String relative, _Entry created, _Entry active) {
    if (_entry(relative, _regularType) != created ||
        _entry(_target, _regularType) != active) {
      throw _unsafe;
    }
    final destination = _path(relative);
    if (Platform.isMacOS) {
      if (created.owner != active.owner || created.group != active.group) {
        _utility('chown', ['${active.owner}:${active.group}', destination]);
      }
      // Changing ownership can clear special permission bits.
      _utility('chmod', [(active.mode & 0xfff).toRadixString(8), destination]);
    } else {
      _utility('cp', [
        '--attributes-only',
        '--preserve=mode,ownership',
        '--no-dereference',
        '--no-target-directory',
        '--',
        _path(_target),
        destination,
      ]);
    }
    final result = _entry(relative, _regularType);
    if (!_sameEntry(created, result) ||
        result.mode != active.mode ||
        result.owner != active.owner ||
        result.group != active.group ||
        result.links != 1) {
      throw _unsafe;
    }
    return result;
  }

  ({_Entry entry, bool created}) _reserve(String relative, int owner) {
    final path = _path(relative);
    var created = false;
    if (_type(path) == FileSystemEntityType.notFound) {
      try {
        File(path).createSync(exclusive: true);
        created = true;
      } on FileSystemException {
        if (_type(path) != FileSystemEntityType.file) rethrow;
      }
    }
    final entry = _entry(relative, _regularType);
    if (entry.owner != owner || entry.links != 1) throw _unsafe;
    return (entry: entry, created: created);
  }

  void _write(String relative, List<int> bytes) {
    File(_path(relative)).writeAsBytesSync(bytes, flush: true);
  }

  void _verify(String relative, List<int> expected, _Entry entry) {
    if (_entry(relative, _regularType) != entry) throw _unsafe;
    _verifyBytes(relative, expected);
    if (_entry(relative, _regularType) != entry) throw _unsafe;
  }

  void _verifyBytes(String relative, List<int> expected) {
    final input = File(_path(relative)).openSync();
    try {
      if (input.lengthSync() != expected.length) throw _unavailable;
      final observed = input.readSync(expected.length);
      if (observed.length != expected.length ||
          input.readByteSync() != -1 ||
          input.lengthSync() != expected.length) {
        throw _unavailable;
      }
      for (var i = 0; i < observed.length; i++) {
        if (observed[i] != expected[i]) throw _unavailable;
      }
    } finally {
      input.closeSync();
    }
  }

  /// Whether a replacement or its recovery storage overlaps protected scope.
  static bool overlapsProtectedPaths(Iterable<String> protected) =>
      _overlaps(protected, [configurationFile, storagePath]);

  bool protectsReplacement(Iterable<String> protected) =>
      _overlaps(protected, [_target, _storage]);

  static bool _overlaps(Iterable<String> protected, List<String> targets) =>
      protected.any((path) {
        final key = path.toLowerCase();
        return targets.any((target) {
          final normalized = target.toLowerCase();
          return key == normalized ||
              key.startsWith('$normalized/') ||
              normalized.startsWith('$key/');
        });
      });

  void _checkProtections(List<String> protected) {
    if (protectsReplacement(protected)) {
      throw const ConfigEditWriteFailure(
        'Configuration edit or its private storage overlaps a protected path.',
      );
    }
  }

  _Entry _privateDirectory(String relative, int owner) {
    final observed = _entry(relative, _directoryType);
    if (observed.owner != owner ||
        (observed.mode & 0xfff) != _ownerOnlyDirectory) {
      throw _unsafe;
    }
    return observed;
  }

  bool _ownsDirectory(String relative, _Entry entry) {
    try {
      return _sameEntry(entry, _privateDirectory(relative, entry.owner));
    } on ConfigEditWriteFailure {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  void _removeOwned(String relative, _Entry? entry) {
    if (entry == null) return;
    try {
      final current = _entry(relative, _regularType);
      if (_sameEntry(entry, current) && current.links == 1) {
        File(_path(relative)).deleteSync();
      }
    } on ConfigEditWriteFailure {
      // Keep entries whose identity cannot be verified.
    } on FileSystemException {
      // Cleanup cannot replace the operation outcome.
    }
  }

  String _path(String relative) {
    try {
      return project.resolve(relative);
    } on FormatException {
      throw _unsafe;
    }
  }

  _Entry _entry(String relative, int type) {
    final path = _path(relative);
    final macOS = Platform.isMacOS;
    final result = _utility(
      'stat',
      macOS
          ? ['-f', '%d:%i:%Op:%u:%g:%l:%f', path]
          : ['--format=%d:%i:%f:%u:%g:%h', '--', path],
    );
    final fields = result.trim().split(':');
    if (fields.length != (macOS ? 7 : 6)) throw _unavailable;
    final parsed = [
      for (var i = 0; i < fields.length; i++)
        int.tryParse(fields[i], radix: i == 2 ? (macOS ? 8 : 16) : 10),
    ];
    if (parsed.any((field) => field == null) || (parsed[2]! & 0xf000) != type) {
      throw _unsafe;
    }
    if (macOS) {
      // BSD mode bits exclude ACLs and file flags. Refuse entries with
      // either instead of losing permissions or treating storage as private.
      if (parsed[6] != 0) throw _unsafe;
      final listing = _utility('ls', ['-ldbe', path]);
      if (listing.trimRight().contains('\n') ||
          listing.length < 11 ||
          listing[10] == '+') {
        throw _unsafe;
      }
    }
    return (
      device: parsed[0]!,
      inode: parsed[1]!,
      mode: parsed[2]!,
      owner: parsed[3]!,
      group: parsed[4]!,
      links: parsed[5]!,
    );
  }

  static bool _sameEntry(_Entry left, _Entry right) =>
      left.device == right.device && left.inode == right.inode;

  static FileSystemEntityType _type(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false);

  static String _utility(String name, List<String> arguments) {
    for (final directory in ['/usr/bin', '/bin']) {
      final executable = '$directory/$name';
      if (!File(executable).existsSync()) continue;
      final ProcessResult result;
      try {
        result = Process.runSync(
          executable,
          arguments,
          environment: const {'LC_ALL': 'C'},
          includeParentEnvironment: false,
        );
      } on ProcessException {
        throw _unavailable;
      }
      if (result.exitCode != 0 ||
          (Platform.isMacOS && (result.stderr as String).isNotEmpty)) {
        throw _unavailable;
      }
      return result.stdout as String;
    }
    throw _unavailable;
  }
}
