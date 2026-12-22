import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'changes.dart';
import 'config_edit_writer.dart';
import 'create_journal.dart';
import 'project.dart';

final class LocalizationGeneratorUnavailable implements Exception {
  const LocalizationGeneratorUnavailable();
}

final class LocalizationGenerationFailure implements Exception {
  const LocalizationGenerationFailure(this.reason);

  final String reason;
}

const _publicationRoot = '.devkit/l10n-publications';
final _publicationPath = RegExp(
  r'^\.devkit/l10n-publications/[0-9a-f]{64}\.json$',
);
const _maxReceipt = 128 * 1024;
const _invalidPublication = FormatException(
  'Invalid localization publication receipt.',
);

Map<String, String> _publishedHashes(Project project, String id) {
  final hashes = CreateJournal(project).completedHashes(id);
  if (hashes.length != 1 || !_publicationPath.hasMatch(hashes.keys.single)) {
    return hashes;
  }
  final path = hashes.keys.single;
  if (p.posix.basenameWithoutExtension(path) != hashes[path]) {
    throw _invalidPublication;
  }
  final location = project.resolve(path);
  if (FileSystemEntity.typeSync(location, followLinks: false) !=
      FileSystemEntityType.file) {
    throw _invalidPublication;
  }
  final input = File(location).openSync();
  final List<int> bytes;
  try {
    bytes = input.readSync(_maxReceipt + 1);
  } finally {
    input.closeSync();
  }
  if (bytes.length > _maxReceipt ||
      sha256.convert(bytes).toString() != hashes[path]) {
    throw _invalidPublication;
  }
  try {
    final text = utf8.decode(bytes);
    final record = jsonDecode(text);
    if (record is! Map<String, dynamic> ||
        record['schema_version'] != 1 ||
        record['scope'] != 'flutter_locale_refresh' ||
        record['files'] is! Map<String, dynamic> ||
        jsonEncode(record) != text) {
      throw _invalidPublication;
    }
    final output = record['files'] as Map<String, dynamic>;
    if (output.values.any((hash) => hash is! String)) throw _invalidPublication;
    return output.cast<String, String>();
  } on FormatException {
    throw _invalidPublication;
  } on StackOverflowError {
    throw _invalidPublication;
  }
}

Map<String, String> _fileHashes(Map<String, List<int>> files) => {
  for (final entry in files.entries)
    entry.key: sha256.convert(entry.value).toString(),
};

bool _sameHashes(Map<String, String> left, Map<String, String> right) =>
    left.length == right.length &&
    left.entries.every((e) => e.value == right[e.key]);

/// An incomplete receipt never authorizes another update. The caller must
/// inspect the recorded paths before deciding whether recovery is needed.
final class LocalizationRefreshFailure implements Exception {
  const LocalizationRefreshFailure(this.transactionId, this.backup);
  final String transactionId;
  final String? backup;
}

/// Replaces a single changed generated locale under the localization edit lock.
/// The create journal owns a metadata record, not the replaced Dart source.
Future<({String transactionId, String backup})> refreshLocalizationPublication({
  required Project project,
  required String transactionId,
  required String planDigest,
  required String entrypoint,
  required Map<String, List<int>> files,
  required Map<String, String> baselineHashes,
  required List<String> Function() recheck,
  Future<void> Function()? verifyInputs,
}) async {
  final next = _fileHashes(files);
  final changed = [
    for (final path in next.keys)
      if (next[path] != baselineHashes[path]) path,
  ];
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(planDigest) ||
      !next.containsKey(entrypoint) ||
      changed.length != 1 ||
      changed.single == entrypoint ||
      files.values.any((bytes) => bytes.isEmpty) ||
      files.values.fold<int>(0, (sum, bytes) => sum + bytes.length) >
          maxProjectDocumentBytes) {
    throw const FormatException(
      'Review exactly one changed generated locale file.',
    );
  }
  final path = changed.single;
  final journal = CreateJournal(project);
  final writer = ConfigEditWriter.forLocalization(project, path);
  List<String> protections() {
    final paths = recheck();
    if (ConfigEditWriter.forLocalization(
          project,
          _publicationRoot,
        ).protectsReplacement(paths) ||
        ConfigEditWriter.forLocalization(
          project,
          CreateJournal.storagePath,
        ).protectsReplacement(paths)) {
      throw const FormatException(
        'Publication metadata overlaps a protected path.',
      );
    }
    return paths;
  }

  Map<String, List<int>> baseline(List<String> protected) {
    final current = captureLocalizationPublication(
      project,
      transactionId,
      next.keys,
      protected,
    );
    if (!_sameHashes(_fileHashes(current), baselineHashes)) {
      throw const FormatException('The publication baseline changed.');
    }
    return current;
  }

  final original = baseline(protections());
  CreateOperation? operation;
  String? retained;
  String? manifest;
  void verifyReceipt() {
    final active = operation;
    if (active == null) return;
    final record = journal.inspect(active.id);
    final row = (record['paths'] as List).single as Map;
    if (row['path'] != manifest ||
        row['status'] != 'matches' ||
        row['recorded_created'] != true ||
        row['actual_sha256'] != p.posix.basenameWithoutExtension(manifest!)) {
      throw _invalidPublication;
    }
  }

  try {
    retained = await writer.replace(
      originalBytes: original[path]!,
      candidateBytes: files[path]!,
      recheck: () {
        final paths = protections();
        baseline(paths);
        verifyReceipt();
        return paths;
      },
      onStaged: (backup) {
        final paths = protections();
        final text = jsonEncode({
          'schema_version': 1,
          'scope': 'flutter_locale_refresh',
          'from_transaction': transactionId,
          'plan_sha256': planDigest,
          'baseline_files': baselineHashes,
          'files': next,
          'changed_path': path,
          'backup': backup,
        });
        final bytes = utf8.encode(text);
        if (bytes.length > _maxReceipt) throw _invalidPublication;
        final digest = sha256.convert(bytes).toString();
        final destination = '$_publicationRoot/$digest.json';
        manifest = destination;
        final transaction = journal.begin({destination: digest});
        operation = transaction;
        CreateFiles(
          project,
          protectedPaths: paths,
        ).apply({destination: text}, onCreated: transaction.markCreated);
      },
    );
    final active = operation!;
    await verifyInputs?.call();
    _captureFiles(project, next, next.keys, protections());
    verifyReceipt();
    active.complete();
    return (transactionId: active.id, backup: retained);
  } on Exception catch (error) {
    final active = operation;
    if (active == null) rethrow;
    throw LocalizationRefreshFailure(
      active.id,
      retained ?? (error is ConfigEditWriteFailure ? error.backupPath : null),
    );
  }
}

/// Reads only an exact, previously recorded output set. A local receipt is
/// evidence of the baseline, never independent authorization to replace it.
Map<String, List<int>> captureLocalizationPublication(
  Project project,
  String transactionId,
  Iterable<String> destinations,
  List<String> protectedPaths,
) {
  return _captureFiles(
    project,
    _publishedHashes(project, transactionId),
    destinations,
    protectedPaths,
  );
}

Map<String, List<int>> _captureFiles(
  Project project,
  Map<String, String> hashes,
  Iterable<String> destinations,
  List<String> protectedPaths,
) {
  final paths = destinations.toList()..sort();
  if (hashes.length != paths.length ||
      paths.toSet().length != paths.length ||
      !paths.every(hashes.containsKey)) {
    throw const FormatException(
      'The publication receipt does not match the configured output set.',
    );
  }
  final files = <String, List<int>>{};
  var remaining = maxProjectDocumentBytes;
  for (final path in paths) {
    final writer = ConfigEditWriter.forLocalization(project, path);
    if (writer.protectsReplacement(protectedPaths)) {
      throw const FormatException(
        'The output or its recovery storage overlaps a protected path.',
      );
    }
    final location = project.resolve(path);
    if (FileSystemEntity.typeSync(location, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FormatException(
        'Expected a regular published localization file at $path.',
      );
    }
    final input = File(location).openSync();
    try {
      final length = input.lengthSync();
      if (length <= 0 || length > remaining) {
        throw const FormatException(
          'Published localization output is empty or exceeds the read limit.',
        );
      }
      final bytes = input.readSync(length);
      if (bytes.length != length ||
          input.lengthSync() != length ||
          sha256.convert(bytes).toString() != hashes[path]) {
        throw FormatException('Published localization file changed at $path.');
      }
      files[path] = bytes;
      remaining -= length;
    } finally {
      input.closeSync();
    }
  }
  return files;
}

/// Runs a prepared Flutter tool against a disposable copy of the ARB inputs.
Future<({String dartDigest, String toolDigest, Map<String, List<int>> files})>
stageFlutterLocalization({
  required String sdkRoot,
  required Map<String, Object?> options,
  required Map<String, List<int>> catalogs,
  required String outputBasename,
  required List<String> expectedFiles,
  required String newline,
}) async {
  final root = p.normalize(sdkRoot);
  final cache = p.join(root, 'bin', 'cache');
  final dart = p.join(
    cache,
    'dart-sdk',
    'bin',
    Platform.isWindows ? 'dart.exe' : 'dart',
  );
  final snapshot = p.join(cache, 'flutter_tools.snapshot');
  if (!p.isAbsolute(root) ||
      [dart, snapshot].any(
        (file) =>
            FileSystemEntity.typeSync(file, followLinks: false) !=
            FileSystemEntityType.file,
      )) {
    throw const LocalizationGeneratorUnavailable();
  }

  final stage = Directory.systemTemp.createTempSync('devkit-l10n-preview-');
  try {
    final [dartDigest, toolDigest] = await Future.wait([
      sha256.bind(File(dart).openRead()).first,
      sha256.bind(File(snapshot).openRead()).first,
    ]);
    final outputPath = 'output/$outputBasename';
    final input = Directory(p.join(stage.path, 'lib', 'input'))
      ..createSync(recursive: true);
    for (final entry in catalogs.entries) {
      File(p.join(input.path, entry.key)).writeAsBytesSync(entry.value);
    }
    File(p.join(stage.path, 'pubspec.yaml')).writeAsStringSync(
      [
        'name: devkit_l10n_preview',
        'environment:',
        "  sdk: '>=3.9.0 <4.0.0'",
        'dependencies:',
        '  flutter:',
        '    sdk: flutter',
        '  flutter_localizations:',
        '    sdk: flutter',
        'flutter:',
        '  generate: true',
        '',
      ].join(newline),
    );
    File(p.join(stage.path, 'l10n.yaml'))
        .writeAsStringSync(jsonEncode({...options, 'output-dir': outputPath}));
    final Process flutter;
    try {
      flutter = await Process.start(
        dart,
        [snapshot, '--suppress-analytics', '--no-version-check', 'gen-l10n'],
        workingDirectory: stage.path,
        environment: {'FLUTTER_ROOT': root, 'CI': 'true'},
      );
    } on ProcessException {
      throw const LocalizationGeneratorUnavailable();
    }
    final streams = [
      flutter.stdout.listen((_) {}),
      flutter.stderr.listen((_) {}),
    ];
    final int status;
    try {
      status = await flutter.exitCode.timeout(const Duration(seconds: 30));
    } on TimeoutException {
      flutter.kill();
      throw const LocalizationGenerationFailure(
        'Flutter localization generation timed out.',
      );
    } finally {
      for (final stream in streams) {
        await stream.cancel();
      }
    }
    if (status != 0) {
      throw LocalizationGenerationFailure(
        'Flutter localization generation exited with status $status.',
      );
    }

    final output = Directory(p.join(stage.path, 'output', outputBasename));
    if (!output.existsSync()) {
      throw const LocalizationGenerationFailure(
        'Flutter did not produce the expected localization output.',
      );
    }
    final entries = await output
        .list(followLinks: false)
        .take(expectedFiles.length + 1)
        .toList();
    final files = <String, File>{
      for (final entry in entries)
        if (entry is File) p.basename(entry.path): entry,
    };
    if (entries.length != expectedFiles.length ||
        !expectedFiles.every(files.containsKey)) {
      throw const LocalizationGenerationFailure(
        'Flutter produced an unexpected localization file set.',
      );
    }
    final outputFiles = <String, List<int>>{};
    var available = maxProjectDocumentBytes;
    for (final name in expectedFiles) {
      final bytes = files[name]!.openSync();
      try {
        final content = bytes.readSync(available + 1);
        if (content.isEmpty || content.length > available) {
          throw const LocalizationGenerationFailure(
            'A generated localization file is empty or exceeds the preview limit.',
          );
        }
        outputFiles[name] = content;
        available -= content.length;
      } finally {
        bytes.closeSync();
      }
    }
    return (
      dartDigest: dartDigest.toString(),
      toolDigest: toolDigest.toString(),
      files: outputFiles,
    );
  } finally {
    stage.deleteSync(recursive: true);
  }
}
