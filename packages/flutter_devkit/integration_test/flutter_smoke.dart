import 'dart:io';

import 'package:path/path.dart' as p;

Future<void> main(List<String> arguments) async {
  if (arguments.any((argument) => argument != '--build-web')) {
    throw ArgumentError(
      'Usage: dart run integration_test/flutter_smoke.dart [--build-web]',
    );
  }
  final buildWeb = arguments.contains('--build-web');
  final repository = File.fromUri(Platform.script).parent.parent;
  final fixtures = Directory(
    p.join(repository.path, 'integration_test', 'fixtures', 'openapi'),
  );
  final scratch = Directory.systemTemp.createTempSync('devkit-flutter-smoke-');
  final project = Directory(p.join(scratch.path, 'app'))..createSync();
  final flutter = Platform.environment['DEVKIT_TEST_FLUTTER'] ?? 'flutter';
  try {
    if (buildWeb) {
      await _run(flutter, [
        'create',
        '--no-pub',
        '--platforms=web',
        '--project-name',
        'contract_smoke_fixture',
        '.',
      ], project);
    }
    for (final (source, target) in [
      ('pubspec.yaml.txt', 'pubspec.yaml'),
      ('contract.yaml', 'contract.yaml'),
      ('widget_test.dart.txt', 'test/widget_test.dart'),
      if (buildWeb) ('main.dart.txt', 'lib/main.dart'),
    ]) {
      final output = File(p.join(project.path, target));
      output.parent.createSync(recursive: true);
      File(p.join(fixtures.path, source)).copySync(output.path);
    }
    final snapshot = p.join(scratch.path, 'devkit.dill');
    await _run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      snapshot,
    ], repository);
    Future<void> devkit(List<String> args) =>
        _run(Platform.resolvedExecutable, [
          snapshot,
          '--project',
          project.path,
          '--json',
          '--no-ai',
          '--offline',
          ...args,
        ], repository);
    await devkit(['init']);
    await devkit(['make', 'model', 'inventory']);
    await devkit(['make', 'screen', 'inventory']);
    await devkit(['api', 'import', 'contract.yaml']);
    await devkit(['api', 'model', 'contract', 'ModelItem', 'inventory_item']);
    for (final (kind, name, operation) in [
      ('list', 'item', 'listItems'),
      ('form', 'edit_item', 'addItem'),
    ]) {
      await devkit([
        'api',
        'generate',
        kind,
        name,
        '--contract',
        'contract',
        '--operation',
        operation,
      ]);
    }
    await devkit(['validate', '--fast']);
    await _run(flutter, ['pub', 'get'], project);
    await _run(flutter, ['analyze', '--no-pub'], project);
    await _run(flutter, [
      'test',
      '--no-pub',
      '--reporter',
      'expanded',
    ], project);
    if (buildWeb) {
      await _run(flutter, ['build', 'web', '--no-pub'], project);
      final webRoot = Directory(p.join(project.path, 'build', 'web'));
      if (!File(p.join(webRoot.path, 'index.html')).existsSync() ||
          !File(p.join(webRoot.path, 'main.dart.js')).existsSync()) {
        throw StateError('Flutter did not produce the expected Web output.');
      }
    }
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

Future<void> _run(
  String executable,
  List<String> args,
  Directory directory,
) async {
  stdout.writeln([executable, ...args].join(' '));
  final result = await Process.run(
    executable,
    args,
    workingDirectory: directory.path,
    runInShell: Platform.isWindows && executable.toLowerCase().endsWith('.bat'),
  );
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) {
    throw StateError('Process exited with status ${result.exitCode}.');
  }
}
