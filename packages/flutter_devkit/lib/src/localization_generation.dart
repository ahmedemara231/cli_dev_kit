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
  return _manifestHashes(_readRefreshManifest(project, hashes)['files']);
}

Map<String, String> _manifestHashes(Object? input) {
  if (input is! Map<String, dynamic> ||
      input.isEmpty ||
      input.values.any(
        (hash) => hash is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash),
      )) {
    throw _invalidPublication;
  }
  return input.cast<String, String>();
}

Map<String, dynamic> _readRefreshManifest(
  Project project,
  Map<String, String> hashes,
) {
  if (hashes.length != 1 || !_publicationPath.hasMatch(hashes.keys.single)) {
    throw _invalidPublication;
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
    if (record.length != 8 ||
        record['plan_sha256'] is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(record['plan_sha256'] as String)) {
      throw _invalidPublication;
    }
    return record;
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

/// Examines recorded refresh outcomes without treating an identical hash as
/// proof of ownership or making any recovery changes.
Map<String, Object?> inspectLocalizationRefresh(
  Project project,
  String transactionId,
  String entrypoint,
  Iterable<String> destinations,
  List<String> protectedPaths, {
  String? untranslatedReport,
}) {
  final receipt = CreateJournal(project).recordedPlan(transactionId);
  final record = _readRefreshManifest(project, receipt.hashes);
  final previous = record['from_transaction'];
  final changed = record['changed_path'];
  final backup = record['backup'];
  final baseline = _manifestHashes(record['baseline_files']);
  final next = _manifestHashes(record['files']);
  final paths = destinations.toSet();
  if (previous is! String ||
      previous == transactionId ||
      changed is! String ||
      changed == entrypoint ||
      changed == untranslatedReport ||
      !paths.contains(changed) ||
      !paths.contains(entrypoint) ||
      (untranslatedReport != null && !paths.contains(untranslatedReport)) ||
      backup is! String ||
      !RegExp(r'^\.devkit/l10n-edits/edit-[a-zA-Z0-9_-]{6,64}/backup\.yaml$')
          .hasMatch(backup) ||
      next.length != paths.length ||
      baseline.length != paths.length ||
      !paths.every(next.containsKey) ||
      !paths.every(baseline.containsKey) ||
      paths.any(
        (path) => (next[path] != baseline[path]) != (path == changed),
      ) ||
      !_sameHashes(_publishedHashes(project, previous), baseline)) {
    throw _invalidPublication;
  }

  var remaining = maxProjectDocumentBytes * 2;
  String observe(String path, String original, [String? refreshed]) {
    final key = path.toLowerCase();
    for (final protected in protectedPaths) {
      final prefix = protected.toLowerCase();
      if (key == prefix ||
          key.startsWith('$prefix/') ||
          prefix.startsWith('$key/')) {
        return 'protected';
      }
    }
    try {
      final location = project.resolve(path);
      final type = FileSystemEntity.typeSync(location, followLinks: false);
      if (type == FileSystemEntityType.notFound) return 'missing';
      if (type != FileSystemEntityType.file) return 'unsafe';
      final file = File(location);
      final before = file.statSync();
      if (before.size > remaining || before.size > maxProjectDocumentBytes) {
        return 'unsafe';
      }
      final input = file.openSync();
      final List<int> bytes;
      try {
        bytes = input.readSync(before.size);
      } finally {
        input.closeSync();
      }
      remaining -= bytes.length;
      final after = File(project.resolve(path)).statSync();
      if (bytes.length != before.size ||
          after.size != before.size ||
          after.type != FileSystemEntityType.file ||
          after.changed != before.changed ||
          after.modified != before.modified ||
          after.mode != before.mode) {
        return 'unsafe';
      }
      final digest = sha256.convert(bytes).toString();
      if (digest == original) return 'original';
      return digest == refreshed ? 'refreshed' : 'changed';
    } on FileSystemException {
      return 'unsafe';
    } on FormatException {
      return 'unsafe';
    }
  }

  final output = observe(changed, baseline[changed]!, next[changed]);
  final retained = observe(backup, baseline[changed]!);
  final siblings = {
    for (final path in paths.toList()..sort())
      if (path != changed) path: observe(path, baseline[path]!),
  };
  final matched = siblings.values.every((state) => state == 'original');
  return {
    'status':
        receipt.complete &&
            output == 'refreshed' &&
            retained == 'original' &&
            matched
        ? 'passed'
        : 'review_required',
    'transaction_id': transactionId,
    'receipt_status': receipt.complete ? 'complete' : 'incomplete',
    'from_transaction': previous,
    'changed_path': changed,
    'output_status': output,
    'backup': backup,
    'backup_status': retained,
    'siblings_match': matched,
    'siblings': siblings,
    'automatic_recovery': false,
  };
}

/// An incomplete receipt never authorizes another update. The caller must
/// inspect the recorded paths before deciding whether recovery is needed.
final class LocalizationRefreshFailure implements Exception {
  const LocalizationRefreshFailure(this.transactionId, this.backup);
  final String transactionId;
  final String? backup;
}

/// Builds the exact successor of one selected refresh. The CLI binds both
/// this output and the complete isolated generation to the approval.
Map<String, List<int>> selectLocalizationRefresh({
  required Map<String, List<int>> baseline,
  required Map<String, List<int>> generated,
  required String entrypoint,
  required String selected,
  String? untranslatedReport,
}) {
  final before = _fileHashes(baseline);
  final after = _fileHashes(generated);
  if (before.length != after.length ||
      !before.keys.every(after.containsKey) ||
      !before.containsKey(entrypoint) ||
      before[entrypoint] != after[entrypoint] ||
      (untranslatedReport != null &&
          (untranslatedReport == entrypoint ||
              !before.containsKey(untranslatedReport) ||
              before[untranslatedReport] != after[untranslatedReport]))) {
    throw const FormatException(
      'A locale selection requires the same published files and unchanged entrypoint and report.',
    );
  }
  if (selected == entrypoint ||
      selected == untranslatedReport ||
      !selected.endsWith('.dart') ||
      before[selected] == after[selected]) {
    throw const FormatException('Select one changed generated locale file.');
  }
  final successor = {...baseline, selected: generated[selected]!};
  if (successor.values.any((bytes) => bytes.isEmpty) ||
      successor.values.fold<int>(0, (sum, bytes) => sum + bytes.length) >
          maxProjectDocumentBytes) {
    throw const FormatException(
      'The selected publication is empty or exceeds the size limit.',
    );
  }
  return successor;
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
  String? untranslatedReport,
}) async {
  final next = _fileHashes(files);
  if (untranslatedReport != null &&
      (untranslatedReport == entrypoint ||
          !next.containsKey(untranslatedReport) ||
          next[untranslatedReport] != baselineHashes[untranslatedReport])) {
    throw const FormatException(
      'Locale refresh requires the unchanged published untranslated report.',
    );
  }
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
Future<
  ({
    String dartDigest,
    String toolDigest,
    Map<String, List<int>> files,
    List<int>? untranslatedReport,
  })
>
stageFlutterLocalization({
  required String sdkRoot,
  required Map<String, Object?> options,
  required Map<String, List<int>> catalogs,
  required String outputBasename,
  required List<String> expectedFiles,
  required String newline,
  required bool includeUntranslatedReport,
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
    const stagedReport = 'untranslated.json';
    File(p.join(stage.path, 'l10n.yaml')).writeAsStringSync(
      jsonEncode({
        ...options,
        'output-dir': outputPath,
        if (includeUntranslatedReport)
          'untranslated-messages-file': stagedReport,
      }),
    );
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
    var available = maxProjectDocumentBytes;
    List<int> readOutput(File file) {
      if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const LocalizationGenerationFailure(
          'Flutter did not produce a regular localization output file.',
        );
      }
      final bytes = file.openSync();
      try {
        final content = bytes.readSync(available + 1);
        if (content.isEmpty || content.length > available) {
          throw const LocalizationGenerationFailure(
            'A generated localization file is empty or exceeds the preview limit.',
          );
        }
        available -= content.length;
        return content;
      } finally {
        bytes.closeSync();
      }
    }

    final outputFiles = {
      for (final name in expectedFiles) name: readOutput(files[name]!),
    };
    final report = includeUntranslatedReport
        ? readOutput(File(p.join(stage.path, stagedReport)))
        : null;
    if (report != null) {
      try {
        final parsed = jsonDecode(utf8.decode(report));
        if (parsed is! Map<String, dynamic> ||
            parsed.values.any(
              (messages) =>
                  messages is! List || messages.any((key) => key is! String),
            )) {
          throw const FormatException();
        }
      } on FormatException {
        throw const LocalizationGenerationFailure(
          'Flutter produced an invalid untranslated report.',
        );
      }
    }
    return (
      dartDigest: dartDigest.toString(),
      toolDigest: toolDigest.toString(),
      files: outputFiles,
      untranslatedReport: report,
    );
  } finally {
    stage.deleteSync(recursive: true);
  }
}
