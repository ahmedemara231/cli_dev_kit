import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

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

/// Reads only an exact, previously recorded output set. A local receipt is
/// evidence of the baseline, never independent authorization to replace it.
Map<String, List<int>> captureLocalizationPublication(
  Project project,
  String transactionId,
  Iterable<String> destinations,
  List<String> protectedPaths,
) {
  final hashes = CreateJournal(project).completedHashes(transactionId);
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
