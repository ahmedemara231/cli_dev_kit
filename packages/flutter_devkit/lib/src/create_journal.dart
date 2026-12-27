import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'project.dart';

/// Records create-only plans and observed writes without retaining file bodies.
final class CreateJournal {
  CreateJournal(this.project);

  final Project project;

  static const storagePath = '.devkit/transactions';
  static const _maxRecordBytes = 1024 * 1024;
  static const _stagingPrefix = '.stage-';
  static final _id = RegExp(r'^create-[0-9a-f]{32}$');
  static final _hash = RegExp(r'^[0-9a-f]{64}$');
  static final _createdName = RegExp(r'^created-([0-9]{6})$');

  /// Persists the plan before any caller writes its output files.
  CreateOperation begin(Map<String, String> expectedSha256) {
    final hashes = _validatePaths(expectedSha256);
    for (final path in hashes.keys) {
      if (_type(project.resolve(path)) != FileSystemEntityType.notFound) {
        throw FormatException('Transaction output already exists: $path');
      }
    }
    final random = Random.secure();
    final id =
        'create-${List.generate(16, (_) {
          return random.nextInt(256).toRadixString(16).padLeft(2, '0');
        }).join()}';
    final plan = _encode({'schema_version': 1, 'id': id, 'paths': hashes});
    Directory(project.resolve(storagePath)).createSync(recursive: true);
    _publish('$storagePath/$id', 'plan.json', plan);
    return CreateOperation._(this, id, hashes);
  }

  /// Lists validated receipt summaries without reading output contents.
  List<Map<String, Object?>> list() => [
    for (final id in _operationIds()) _readOperation(id).summary,
  ];

  List<String> _operationIds() {
    final location = project.resolve(storagePath);
    final type = _type(location);
    if (type == FileSystemEntityType.notFound) return [];
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('Expected a transaction journal directory.');
    }
    return _entries(location);
  }

  /// Reads a fully recorded create plan without following output paths.
  /// Completion is separate because the caller may have failed final checks.
  ({Map<String, String> hashes, bool complete}) recordedPlan(String id) {
    final operation = _readOperation(id);
    if (operation.created.length != operation.hashes.length) {
      throw const FormatException('Missing creation receipts.');
    }
    return (
      hashes: Map.unmodifiable(operation.hashes),
      complete: operation.complete,
    );
  }

  /// Validates a complete receipt without opening its untrusted output paths.
  Map<String, String> completedHashes(String id) {
    final operation = recordedPlan(id);
    if (!operation.complete) {
      throw const FormatException('Expected a completed create transaction.');
    }
    return operation.hashes;
  }

  /// Reports persisted receipts and current file evidence without changing files.
  Map<String, Object?> inspect(String id) {
    final operation = _readOperation(id);
    return {
      ...operation.summary,
      'paths': [
        for (final entry in operation.hashes.entries)
          {
            'path': entry.key,
            'expected_sha256': entry.value,
            'recorded_created': operation.created.contains(entry.key),
            ..._evidence(entry.key, entry.value),
          },
      ],
    };
  }

  /// Assesses recovery of an interrupted create from current local evidence.
  /// A review candidate still requires independent ownership confirmation.
  Map<String, Object?> planRecovery(
    String id, {
    Iterable<String> protectedPaths = const [],
  }) {
    final operation = _readOperation(id);
    final competing = [
      for (final other in _operationIds())
        if (other != id)
          for (final path in _readOperation(other).created)
            (id: other, path: path.toLowerCase()),
    ];
    return _recoveryPlan(operation, _protections(protectedPaths), competing);
  }

  /// Exports current evidence for incomplete creates. Completed transactions
  /// contribute competing claims without opening their own outputs.
  Map<String, Object?> recoveryReport({
    Iterable<String> protectedPaths = const [],
  }) {
    final protected = _protections(protectedPaths);
    final ids = _operationIds();
    const oversized = FormatException(
      'Recovery report exceeds the journal limit. Inspect individual transactions.',
    );
    if (ids.length > 1024) throw oversized;
    final interrupted = <_OperationRecord>[];
    final claims = <({String id, String path})>[];
    var planned = 0;
    var pathUnits = 0;
    for (final id in ids) {
      final operation = _readOperation(id);
      planned += operation.hashes.length;
      for (final path in operation.hashes.keys) {
        pathUnits += path.length;
      }
      if (planned > 4096 || pathUnits > _maxRecordBytes) throw oversized;
      if (!operation.complete) interrupted.add(operation);
      for (final path in operation.created) {
        claims.add((id: id, path: path.toLowerCase()));
      }
    }

    var remaining = 64 * 1024 * 1024;
    bool reserve(int size) {
      if (size > remaining) return false;
      remaining -= size;
      return true;
    }

    final operations = <Map<String, Object?>>[];
    var paths = 0;
    var candidates = 0;
    var competing = 0;
    var protectedCount = 0;
    var claimReferences = 0;
    for (final operation in interrupted) {
      final plan = _recoveryPlan(
        operation,
        protected,
        claims,
        reserve: reserve,
      );
      operations.add(plan);
      candidates += plan['review_candidates'] as int;
      for (final row in plan['paths'] as List) {
        paths++;
        final receipts = row['competing_receipts'] as List;
        claimReferences += receipts.length;
        if (claimReferences > 65536) throw oversized;
        if (receipts.isNotEmpty) competing++;
        if (row['status'] == 'protected') protectedCount++;
      }
    }
    return {
      'schema_version': 1,
      'status': interrupted.isEmpty ? 'passed' : 'review_required',
      'automatic_recovery': false,
      'counts': {
        'transactions': ids.length,
        'incomplete': interrupted.length,
        'paths': paths,
        'review_candidates': candidates,
        'competing_paths': competing,
        'protected_paths': protectedCount,
      },
      'operations': operations,
    };
  }

  static List<String> _protections(Iterable<String> paths) => [
    for (final path in paths)
      validateRelativePath(path).join('/').toLowerCase(),
  ];

  Map<String, Object?> _recoveryPlan(
    _OperationRecord operation,
    List<String> protected,
    List<({String id, String path})> competing, {
    bool Function(int size)? reserve,
  }) {
    final paths = <Map<String, Object?>>[];
    for (final entry in operation.hashes.entries) {
      final key = entry.key.toLowerCase();
      final isProtected = protected.any((root) => _overlaps(root, key));
      final claims = {
        for (final claim in competing)
          if (claim.id != operation.id && _overlaps(claim.path, key)) claim.id,
      }.toList()..sort();
      final recorded = operation.created.contains(entry.key);
      final evidence = isProtected
          ? {'status': 'protected'}
          : _evidence(entry.key, entry.value, reserve: reserve);
      final disposition = switch (evidence['status']) {
        'protected' => 'preserve_protected',
        'missing' => 'no_output',
        'unsafe' => 'preserve_unsafe',
        'changed' => 'preserve_changed',
        'matches' when operation.complete => 'preserve_completed',
        'matches' when claims.isNotEmpty => 'preserve_competing_receipts',
        'matches' when !recorded => 'preserve_unconfirmed',
        'matches' => 'review_candidate',
        _ => 'preserve_unsafe',
      };
      paths.add({
        'path': entry.key,
        'expected_sha256': entry.value,
        'recorded_created': recorded,
        ...evidence,
        'competing_receipts': claims,
        'disposition': disposition,
      });
    }
    final candidates = paths
        .where((path) => path['disposition'] == 'review_candidate')
        .length;
    return {
      ...operation.summary,
      'review_candidates': candidates,
      'ownership_confirmation_required': candidates > 0,
      'paths': paths,
    };
  }

  static bool _overlaps(String left, String right) =>
      left == right || left.startsWith('$right/') || right.startsWith('$left/');

  Map<String, Object?> _evidence(
    String path,
    String expected, {
    bool Function(int size)? reserve,
  }) {
    try {
      final target = project.resolve(path);
      switch (_type(target)) {
        case FileSystemEntityType.notFound:
          return {'status': 'missing'};
        case FileSystemEntityType.file:
          final file = File(target);
          final before = file.statSync();
          if (before.type != FileSystemEntityType.file) {
            return {'status': 'unsafe'};
          }
          if (reserve != null && !reserve(before.size)) {
            return {'status': 'unsafe', 'reason': 'output_byte_limit'};
          }
          final actual = _digest(file, before.size);
          final after = File(project.resolve(path)).statSync();
          if (actual == null ||
              after.type != FileSystemEntityType.file ||
              before.size != after.size ||
              before.mode != after.mode ||
              before.modified != after.modified ||
              before.changed != after.changed) {
            return {'status': 'unsafe'};
          }
          return {
            'status': actual == expected ? 'matches' : 'changed',
            'actual_sha256': actual,
          };
        default:
          return {'status': 'unsafe'};
      }
    } on FormatException {
      return {'status': 'unsafe'};
    } on FileSystemException {
      return {'status': 'unsafe'};
    }
  }

  static String? _digest(File file, int length) {
    final buffer = Uint8List(64 * 1024);
    final result = _DigestSink();
    final hash = sha256.startChunkedConversion(result);
    final input = file.openSync();
    try {
      if (input.lengthSync() != length) return null;
      var remaining = length;
      while (remaining > 0) {
        final count = input.readIntoSync(
          buffer,
          0,
          min(buffer.length, remaining),
        );
        if (count == 0) return null;
        hash.addSlice(buffer, 0, count, false);
        remaining -= count;
      }
      // Check the same open file before accepting its byte evidence.
      if (input.readByteSync() != -1 || input.lengthSync() != length) {
        return null;
      }
      hash.close();
      return result.value.toString();
    } finally {
      input.closeSync();
    }
  }

  _OperationRecord _readOperation(String id) {
    if (!_id.hasMatch(id)) {
      throw const FormatException('Invalid create transaction ID.');
    }
    final relative = '$storagePath/$id';
    final location = project.resolve(relative);
    if (_type(location) != FileSystemEntityType.directory) {
      throw FormatException('Expected a transaction directory for $id.');
    }
    final plan = _readRecord('$relative/plan.json', id);
    final paths = plan['paths'];
    if (plan.length != 3 || paths is! Map<String, dynamic>) {
      throw FormatException('Invalid transaction plan for $id.');
    }
    final hashes = _validatePaths(paths);
    final pathOrder = hashes.keys.toList();
    final created = <String>{};
    final completion = project.resolve('$relative/complete');
    // A writer publishes completion last. If it is visible before listing,
    // every receipt should already be visible in the subsequent scan.
    final completionVisible =
        _type(completion) != FileSystemEntityType.notFound;
    var complete = false;
    for (final name in _entries(location)) {
      if (name == 'plan.json') continue;
      if (name == 'complete') {
        final receipt = _readRecord('$relative/$name/event.json', id);
        if (receipt.length != 2) {
          throw FormatException('Invalid completion receipt for $id.');
        }
        complete = completionVisible;
        continue;
      }
      final match = _createdName.firstMatch(name);
      final index = match == null ? pathOrder.length : int.parse(match[1]!);
      if (index >= pathOrder.length) {
        throw FormatException('Invalid creation receipt name for $id.');
      }
      final path = pathOrder[index];
      final receipt = _readRecord('$relative/$name/event.json', id);
      if (receipt.length != 4 ||
          receipt['path'] != path ||
          receipt['sha256'] != hashes[path]) {
        throw FormatException('Creation receipt does not match plan for $id.');
      }
      created.add(path);
    }
    if (complete && created.length != hashes.length) {
      throw FormatException(
        'Completion receipt has missing creation receipts for $id.',
      );
    }
    return _OperationRecord(id, hashes, created, complete);
  }

  List<String> _entries(String location) {
    final names = <String>[];
    for (final entry in Directory(location).listSync(followLinks: false)) {
      final name = p.basename(entry.path);
      if (name.startsWith(_stagingPrefix) &&
          _type(entry.path) == FileSystemEntityType.directory) {
        continue;
      }
      names.add(name);
    }
    return names..sort();
  }

  Map<String, dynamic> _readRecord(String relative, String id) {
    final path = project.resolve(relative);
    if (_type(path) != FileSystemEntityType.file) {
      throw FormatException('Expected a regular journal record for $id.');
    }
    final file = File(path).openSync();
    final List<int> bytes;
    try {
      bytes = file.readSync(_maxRecordBytes + 1);
    } finally {
      file.closeSync();
    }
    if (bytes.length > _maxRecordBytes) {
      throw FormatException('Journal record exceeds the size limit for $id.');
    }
    final Map<String, dynamic> record;
    try {
      final text = utf8.decode(bytes);
      final decoded = jsonDecode(text);
      // Records are written by DevKit. Canonical encoding excludes duplicate
      // keys and other ambiguous encodings that jsonDecode alone accepts.
      if (decoded is! Map<String, dynamic> ||
          decoded.values.any(
            (value) => switch (value) {
              String() || int() => false,
              Map<String, dynamic>() => value.values.any(
                (hash) => hash is! String,
              ),
              _ => true,
            },
          ) ||
          '${jsonEncode(decoded)}\n' != text) {
        throw const FormatException('Expected a canonical JSON record.');
      }
      record = decoded;
    } on FormatException {
      throw FormatException('Invalid journal record for $id.');
    }
    final version = record['schema_version'];
    if (version is! int || version != 1 || record['id'] != id) {
      throw FormatException(
        'Journal record version or identity mismatch for $id.',
      );
    }
    return record;
  }

  void _event(String id, String name, Map<String, String> fields) {
    _publish(
      '$storagePath/$id/$name',
      'event.json',
      _encode({'schema_version': 1, 'id': id, ...fields}),
    );
  }

  void _publish(String relative, String name, List<int> bytes) {
    final target = project.resolve(relative);
    if (_type(target) != FileSystemEntityType.notFound) {
      throw const FormatException('Transaction journal record already exists.');
    }
    // Flush in a unique sibling directory. Publishing the nonempty directory
    // leaves a previously published record intact if a competing rename occurs.
    final parent = p.posix.dirname(relative);
    final stage = Directory(project.resolve(parent))
        .createTempSync(_stagingPrefix);
    final stageRecord = '$parent/${p.basename(stage.path)}/$name';
    final file = File(project.resolve(stageRecord))
      ..createSync(exclusive: true);
    file.writeAsBytesSync(bytes, flush: true);
    stage.renameSync(project.resolve(relative));
  }

  static List<int> _encode(Map<String, Object> value) {
    final bytes = utf8.encode('${jsonEncode(value)}\n');
    if (bytes.length > _maxRecordBytes) {
      throw const FormatException(
        'Transaction journal record exceeds the size limit.',
      );
    }
    return bytes;
  }

  static Map<String, String> _validatePaths(Map<String, Object?> input) {
    if (input.isEmpty) {
      throw const FormatException(
        'Transaction plan requires at least one path.',
      );
    }
    final names = input.keys.toList()..sort();
    final outputs = names.map((path) => path.toLowerCase()).toSet();
    final spelling = <String, String>{};
    final result = <String, String>{};
    for (final path in names) {
      final parts = validateRelativePath(path);
      final key = path.toLowerCase();
      if (key == storagePath ||
          key.startsWith('$storagePath/') ||
          storagePath.startsWith('$key/')) {
        throw const FormatException('Output overlaps the transaction journal.');
      }
      var prefix = '';
      for (final part in parts) {
        prefix = prefix.isEmpty ? part : '$prefix/$part';
        final folded = prefix.toLowerCase();
        if (spelling.putIfAbsent(folded, () => prefix) != prefix ||
            (prefix != path && outputs.contains(folded))) {
          throw const FormatException('Transaction output paths conflict.');
        }
      }
      final hash = input[path];
      if (hash is! String || !_hash.hasMatch(hash)) {
        throw const FormatException(
          'Expected lowercase SHA-256 transaction hashes.',
        );
      }
      result[path] = hash;
    }
    return result;
  }

  static FileSystemEntityType _type(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false);
}

/// An active transaction that accepts receipts from its create-only caller.
final class CreateOperation {
  CreateOperation._(this._journal, this.id, this._hashes)
    : _indices = {
        for (final (index, path) in _hashes.keys.indexed) path: index,
      };

  final CreateJournal _journal;
  final String id;
  final Map<String, String> _hashes;
  final Map<String, int> _indices;
  final _created = <String>{};
  var _complete = false;

  /// Records success only after the caller has finished writing this path.
  void markCreated(String path) {
    final index = _indices[path];
    if (index == null || _created.contains(path) || _complete) {
      throw StateError('Creation receipt requires a pending transaction path.');
    }
    final name = 'created-${index.toString().padLeft(6, '0')}';
    _journal._event(id, name, {'path': path, 'sha256': _hashes[path]!});
    _created.add(path);
  }

  /// Records the caller's successful completion after every path was recorded.
  void complete() {
    if (_complete || _created.length != _hashes.length) {
      throw StateError('Transaction completion requires all pending receipts.');
    }
    _journal._event(id, 'complete', {});
    _complete = true;
  }
}

final class _OperationRecord {
  _OperationRecord(this.id, this.hashes, this.created, this.complete);

  final String id;
  final Map<String, String> hashes;
  final Set<String> created;
  final bool complete;

  Map<String, Object?> get summary => {
    'id': id,
    'status': complete ? 'complete' : 'incomplete',
    'planned_paths': hashes.length,
    'recorded_paths': created.length,
  };
}

final class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
