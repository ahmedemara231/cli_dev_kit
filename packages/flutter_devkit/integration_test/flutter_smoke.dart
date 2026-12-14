import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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
    _copyFixtures(fixtures, project, [
      ('pubspec.yaml.txt', 'pubspec.yaml'),
      ('contract.yaml', 'contract.yaml'),
      ('feature.yaml', 'feature.yaml'),
      ('widget_test.dart.txt', 'test/widget_test.dart'),
      ('preview_widget_test.dart.txt', 'test/preview_widget_test.dart'),
      if (buildWeb) ('main.dart.txt', 'lib/main.dart'),
    ]);
    final snapshot = p.join(scratch.path, 'devkit.dill');
    await _run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      snapshot,
    ], repository);
    Future<String> devkit(List<String> args, {Directory? app}) =>
        _run(Platform.resolvedExecutable, [
          snapshot,
          '--project',
          (app ?? project).path,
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
    final preview = await _verifyPreview(project, (args) => devkit(args));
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
      final production = _webArtifactHashes(project, 'build/web');
      await _run(flutter, [
        'build',
        'web',
        '--no-pub',
        '--target',
        preview,
        '--output',
        'build/preview-web',
      ], project);
      _webArtifactHashes(project, 'build/preview-web');
      if (jsonEncode(_webArtifactHashes(project, 'build/web')) !=
          jsonEncode(production)) {
        throw StateError(
          'Building the preview altered the production Web output.',
        );
      }
    }
    final localization = Directory(p.join(scratch.path, 'localization'))
      ..createSync();
    await _verifyLocalization(
      flutter,
      localization,
      Directory(p.join(fixtures.parent.path, 'localization')),
      (args) => devkit(args, app: localization),
    );
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

String _fileHash(File file) =>
    sha256.convert(file.readAsBytesSync()).toString();

Map<String, String> _webArtifactHashes(Directory project, String output) => {
  for (final artifact in ['index.html', 'main.dart.js'])
    artifact: _fileHash(File(p.join(project.path, output, artifact))),
};

Future<String> _verifyPreview(
  Directory project,
  Future<String> Function(List<String>) devkit,
) async {
  File file(String relative) =>
      File(p.joinAll([project.path, ...relative.split('/')]));

  const entrypoint = 'tool/devkit_preview/catalog/inventory_preview.dart';
  const catalog = '.devkit/contracts/contract.json';
  const feature = '.devkit/features/catalog/inventory.yaml';
  const archive = 'contract.archive';
  const args = [
    'preview',
    'catalog',
    'inventory',
    '--contract',
    'contract',
    '--operation',
    'listItems',
    '--status',
    '200',
    '--seed',
    '27',
  ];
  await devkit(['feature', 'import', 'feature.yaml']);
  file('contract.yaml').renameSync(file(archive).path);

  Map<String, String> projectHashes() => {
    for (final entity in project.listSync(recursive: true, followLinks: false))
      if (entity is File && entity.path != file(entrypoint).path)
        p.relative(entity.path, from: project.path): _fileHash(entity),
  };

  final before = projectHashes();
  void verifyUnchanged() {
    final after = projectHashes();
    if (after.length != before.length ||
        before.entries.any((entry) => after[entry.key] != entry.value)) {
      throw StateError('Preview modified files outside its entrypoint.');
    }
  }

  Map report(String text, bool dryRun) {
    final data = (jsonDecode(text) as Map)['data'] as Map;
    final selection = data['feature'] as Map;
    final source = data['source'] as Map;
    final original = source['original_source'] as Map;
    if (data['dry_run'] != dryRun ||
        data['entrypoint'] != entrypoint ||
        (data['files'] as List).single != entrypoint ||
        data['selection'] != 'caller_selected' ||
        data['synthetic'] != true ||
        data['seed'] != 27 ||
        jsonEncode(data['scenarios']) !=
            '["success","loading","empty","error"]' ||
        jsonEncode(data['variants']) !=
            '{"theme":["light","dark"],"direction":["ltr","rtl"]}' ||
        selection['path'] != feature ||
        selection['scope'] != 'catalog' ||
        selection['name'] != 'inventory' ||
        source['path'] != catalog ||
        source['sha256'] != _fileHash(file(catalog)) ||
        source['operation'] != 'listItems' ||
        source['response_status'] != '200' ||
        source['media_type'] != 'application/json' ||
        original['path'] != 'contract.yaml' ||
        original['sha256'] != _fileHash(file(archive))) {
      throw StateError('Unexpected preview selection or provenance.');
    }
    return data;
  }

  final planned = report(await devkit(['--dry-run', ...args]), true);
  if (FileSystemEntity.typeSync(file(entrypoint).parent.path) !=
      FileSystemEntityType.notFound) {
    throw StateError('Preview dry run created an output directory.');
  }
  verifyUnchanged();
  final written = report(await devkit(args), false);
  final digest = _fileHash(file(entrypoint));
  if ((planned['sha256'] as Map)[entrypoint] != digest ||
      (written['sha256'] as Map)[entrypoint] != digest) {
    throw StateError('Preview bytes differ from the planned artifact.');
  }
  verifyUnchanged();
  return entrypoint;
}

void _copyFixtures(
  Directory fixtures,
  Directory project,
  List<(String, String)> files,
) {
  for (final (source, target) in files) {
    final output = File(p.join(project.path, target));
    output.parent.createSync(recursive: true);
    File(p.join(fixtures.path, source)).copySync(output.path);
  }
}

Future<void> _verifyLocalization(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>) devkit,
) async {
  const template = 'lib/strings/messages_en.arb';
  const translation = 'lib/strings/messages_ar.arb';
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('l10n.yaml', 'l10n.yaml'),
    (template, template),
    (translation, translation),
    ('widget_test.dart.txt', 'test/widget_test.dart'),
  ]);
  final catalogs = {
    for (final relative in [template, translation])
      relative: base64Encode(
        File(p.join(project.path, relative)).readAsBytesSync(),
      ),
  };

  void verifyCatalogBytes() {
    for (final entry in catalogs.entries) {
      final file = File(p.join(project.path, entry.key));
      if (base64Encode(file.readAsBytesSync()) != entry.value) {
        throw StateError('Localization tooling changed ${entry.key}.');
      }
    }
  }

  for (final command in ['missing', 'duplicates', 'validate']) {
    final response = jsonDecode(await devkit(['l10n', command])) as Map;
    final data = response['data'] as Map;
    final configuration = data['configuration'] as Map;
    final source = data['source'] as Map;
    final targets = data['targets'] as List;
    final target = targets.length == 1 ? targets.single as Map : const {};
    if (data['status'] != 'passed' ||
        configuration['source'] != 'l10n.yaml' ||
        configuration['arb_directory'] != 'lib/strings' ||
        source['path'] != template ||
        source['status'] != 'passed' ||
        source['locale'] != 'en' ||
        target['path'] != translation ||
        target['status'] != 'passed' ||
        target['locale'] != 'ar' ||
        (data['gaps'] as List).isNotEmpty) {
      throw StateError(
        'Unexpected configured localization report for $command.',
      );
    }
    final verified = switch (command) {
      'missing' => target['missing_count'] == 0,
      'duplicates' =>
        source['duplicate_entries'] == 0 && target['duplicate_entries'] == 0,
      _ =>
        (target['message_validation'] as Map)['placeholder_comparisons'] == 2,
    };
    if (!verified) {
      throw StateError('Localization report omitted expected $command checks.');
    }
    verifyCatalogBytes();
  }

  await _run(flutter, ['pub', 'get'], project);
  await _run(flutter, ['gen-l10n'], project);
  final generated = File(
    p.join(project.path, 'lib/strings/app_localizations.dart'),
  );
  if (!generated.existsSync()) {
    throw StateError('Flutter did not generate AppLocalizations.');
  }
  const usageScope = 'lib/scoped_usage.dart';
  final scopedUsage = File(p.join(project.path, usageScope))
    ..writeAsStringSync('''
import 'strings/app_localizations.dart';
String scopedGreeting(AppLocalizations strings) => strings.greeting('Sam');
''');
  final generatedBytes = base64Encode(generated.readAsBytesSync());
  final usageBytes = base64Encode(scopedUsage.readAsBytesSync());
  final usage =
      jsonDecode(await devkit(['l10n', 'unused', '--path', usageScope])) as Map;
  final data = usage['data'] as Map;
  final evidence = data['generated'] as Map;
  if (data['status'] != 'passed' ||
      evidence['status'] != 'matched' ||
      evidence['path'] != 'lib/strings/app_localizations.dart' ||
      evidence['class'] != 'AppLocalizations' ||
      (data['used_keys'] as List).single != 'greeting' ||
      (data['unused_candidates'] as List).single != 'issuedOn' ||
      (data['references'] as List).cast<Map>().single['path'] != usageScope ||
      base64Encode(generated.readAsBytesSync()) != generatedBytes ||
      base64Encode(scopedUsage.readAsBytesSync()) != usageBytes) {
    throw StateError(
      'Scoped usage did not match the real generated accessors.',
    );
  }
  verifyCatalogBytes();
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
  verifyCatalogBytes();
}

Future<String> _run(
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
  return result.stdout as String;
}
