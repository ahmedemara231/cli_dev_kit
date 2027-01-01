import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> arguments) async {
  if (arguments.length > 1 ||
      arguments.any(
        (arg) => !const {
          '--build-web',
          '--profiles-only',
          '--roles-only',
          '--shared-list-only',
          '--http-only',
          '--starter-only',
          '--custom-only',
        }.contains(arg),
      )) {
    throw ArgumentError(
      'Usage: dart run integration_test/flutter_smoke.dart [--build-web|--profiles-only|--roles-only|--shared-list-only|--http-only|--starter-only|--custom-only]',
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
      (
        'form_preview_widget_test.dart.txt',
        'test/form_preview_widget_test.dart',
      ),
      if (buildWeb) ('main.dart.txt', 'lib/main.dart'),
    ]);
    final manifest = _fileHash(File(p.join(project.path, 'pubspec.yaml')));
    final snapshot = p.join(scratch.path, 'devkit.dill');
    await _run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'bin/devkit.dart',
      '-o',
      snapshot,
    ], repository);
    Future<String> devkit(
      List<String> args, {
      Directory? app,
      int expectedExit = 0,
    }) => _run(
      Platform.resolvedExecutable,
      [
        snapshot,
        '--project',
        (app ?? project).path,
        '--json',
        '--no-ai',
        '--offline',
        ...args,
      ],
      repository,
      expectedExit: expectedExit,
    );
    Future<void> verifyRoleProfiles() async {
      final readingRoom = Directory(p.join(scratch.path, 'reading-room'))
        ..createSync();
      await _verifyReadingRoom(
        flutter,
        readingRoom,
        Directory(p.join(fixtures.parent.path, 'reading_room')),
        (args, {expectedExit = 0}) =>
            devkit(args, app: readingRoom, expectedExit: expectedExit),
      );
      final greenhouse = Directory(p.join(scratch.path, 'greenhouse'))
        ..createSync();
      await _verifyGreenhouse(
        flutter,
        greenhouse,
        Directory(p.join(fixtures.parent.path, 'greenhouse')),
        (args, {expectedExit = 0}) =>
            devkit(args, app: greenhouse, expectedExit: expectedExit),
      );
    }

    if (arguments.isEmpty ||
        buildWeb ||
        arguments.contains('--shared-list-only')) {
      final shared = Directory(p.join(scratch.path, 'shared-list'))
        ..createSync();
      _copyFixtures(fixtures, shared, [
        ('pubspec.yaml.txt', 'pubspec.yaml'),
        ('contract.yaml', 'contract.yaml'),
        ('shared_devkit.yaml', 'devkit.yaml'),
        ('shared.dart.txt', 'lib/shared.dart'),
        ('busy.dart.txt', 'lib/src/busy.dart'),
        ('shared_list_test.dart.txt', 'test/shared_list_test.dart'),
      ]);
      await _run(flutter, ['pub', 'get'], shared);
      await devkit(['api', 'import', 'contract.yaml'], app: shared);
      for (final (kind, name, operation, roles) in const [
        (
          'list',
          'inventory',
          'listItems',
          [
            '--loading-role',
            'busy_state',
            '--empty-role',
            'empty_state',
            '--error-role',
            'failure_state',
            '--retry-role',
            'inventory_action',
          ],
        ),
        (
          'form',
          'edit_item',
          'addItem',
          [
            '--submitting-role',
            'sending_state',
            '--error-role',
            'failure_state',
            '--success-role',
            'saved_state',
            '--submit-role',
            'inventory_action',
          ],
        ),
      ]) {
        final generate = [
          'api',
          'generate',
          kind,
          name,
          '--contract',
          'contract',
          '--operation',
          operation,
          ...roles,
        ];
        final before = _projectFileHashes(shared);
        final preview = jsonDecode(
          await devkit([...generate, '--dry-run'], app: shared),
        );
        _verifyFileHashes(shared, before);
        await devkit(generate, app: shared);
        final output = 'lib/devkit_generated/${name}_$kind.dart';
        _verifyFileHashes(shared, {
          ...before,
          output: preview['data']['sha256'][output] as String,
        });
        final source = File(p.join(shared.path, output)).readAsStringSync();
        final imports = RegExp(
          r'''import ['"]package:contract_smoke_fixture/shared\.dart['"]''',
        ).allMatches(source);
        if (imports.length != 1) {
          throw StateError('$output must import shared.dart exactly once.');
        }
      }
      await _run(flutter, ['analyze', '--no-pub'], shared);
      await _run(flutter, [
        'test',
        '--no-pub',
        '--reporter',
        'expanded',
      ], shared);
      if (arguments.contains('--shared-list-only')) return;
    }

    if (arguments.contains('--roles-only')) {
      await verifyRoleProfiles();
      return;
    }
    if (!arguments.contains('--http-only') &&
        !arguments.contains('--starter-only')) {
      final custom = Directory(p.join(scratch.path, 'custom'))..createSync();
      await _verifyCustomGenerators(
        flutter,
        custom,
        Directory(p.join(fixtures.parent.path, 'custom')),
        (args, {expectedExit = 0}) =>
            devkit(args, app: custom, expectedExit: expectedExit),
      );
      if (arguments.contains('--custom-only')) return;
    }
    if (!arguments.contains('--http-only')) {
      final starter = Directory(p.join(scratch.path, 'starter'))..createSync();
      await _verifyStarter(
        flutter,
        starter,
        Directory(p.join(fixtures.parent.path, 'localization')),
        (args, {expectedExit = 0}) =>
            devkit(args, app: starter, expectedExit: expectedExit),
      );
      if (arguments.contains('--starter-only')) return;
    }
    final delivery = Directory(p.join(scratch.path, 'delivery'))..createSync();
    await _verifyHttpInterceptor(
      delivery,
      Directory(p.join(fixtures.parent.path, 'delivery')),
      (args, {expectedExit = 0}) =>
          devkit(args, app: delivery, expectedExit: expectedExit),
    );
    if (arguments.contains('--http-only')) return;
    await verifyRoleProfiles();
    await devkit(['init']);
    _copyFixtures(fixtures, project, [
      ('basic_test.dart.txt', 'test/basic_test.dart'),
    ]);
    await _verifyMinimalGenerators(project, devkit);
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
    final preview = await _verifyPreview(project, (args) => devkit(args));
    await devkit(['validate', '--fast']);
    await _run(flutter, ['pub', 'get'], project);
    await _run(flutter, ['analyze', '--no-pub'], project);
    await _run(flutter, [
      'test',
      '--no-pub',
      '--reporter',
      'expanded',
    ], project);
    _verifyProfilePackages(project, manifest, const {});
    if (arguments.contains('--profiles-only')) return;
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
    final localizationFixtures = Directory(
      p.join(fixtures.parent.path, 'localization'),
    );
    final sdkRoot = await _verifyLocalization(
      flutter,
      localization,
      localizationFixtures,
      (args, {expectedExit = 0}) =>
          devkit(args, app: localization, expectedExit: expectedExit),
    );
    final report = Directory(p.join(scratch.path, 'localization-report'))
      ..createSync();
    await _verifyUntranslatedReport(
      flutter,
      sdkRoot,
      report,
      localizationFixtures,
      (args, {expectedExit = 0}) =>
          devkit(args, app: report, expectedExit: expectedExit),
    );
    final incremental = Directory(
      p.join(scratch.path, 'localization-incremental'),
    )..createSync();
    await _verifySelectedLocaleRefresh(
      flutter,
      sdkRoot,
      incremental,
      localizationFixtures,
      (args, {expectedExit = 0}) =>
          devkit(args, app: incremental, expectedExit: expectedExit),
    );
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

String _fileHash(File file) =>
    sha256.convert(file.readAsBytesSync()).toString();

Map<String, String> _projectFileHashes(Directory project) => {
  for (final entity in project.listSync(recursive: true, followLinks: false))
    if (entity is File)
      p.posix.joinAll(p.split(p.relative(entity.path, from: project.path))):
          _fileHash(entity),
};

void _verifyFileHashes(Directory project, Map<String, String> expected) {
  final actual = _projectFileHashes(project);
  if (actual.length != expected.length ||
      expected.entries.any((entry) => actual[entry.key] != entry.value)) {
    throw StateError('Preview changed project files.');
  }
}

Map<String, String> _webArtifactHashes(Directory project, String output) => {
  for (final artifact in ['index.html', 'main.dart.js'])
    artifact: _fileHash(File(p.join(project.path, output, artifact))),
};

// Check the actual Pub graph independently of the template or project config.
// The generated collections are compiled and exercised by each app's widgets.
void _verifyProfilePackages(
  Directory project,
  String expectedManifest,
  Set<String> expectedStatePackages,
) {
  final config = File(
    p.join(project.path, '.dart_tool', 'package_config.json'),
  );
  final packages = (jsonDecode(config.readAsStringSync())['packages'] as List)
      .map((row) => row['name'] as String)
      .toSet();
  final state = packages.intersection({'bloc', 'flutter_riverpod', 'riverpod'});
  if (state.length != expectedStatePackages.length ||
      !state.containsAll(expectedStatePackages) ||
      _fileHash(File(p.join(project.path, 'pubspec.yaml'))) !=
          expectedManifest) {
    throw StateError(
      'Unexpected state dependencies or manifest changes in ${p.basename(project.path)}.',
    );
  }
}

Future<void> _verifyHttpInterceptor(
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('profile.yaml', 'profile.yaml'),
    ('verify.dart.txt', 'verify.dart'),
  ]);
  final dart = Platform.resolvedExecutable;
  await _run(dart, ['pub', 'get'], project);
  await devkit(['profile', 'import', 'profile.yaml']);
  await devkit(['init', '--profile', 'delivery', '--profile-version', '1.0.0']);
  await _verifyProfileGenerators(
    project,
    devkit,
    dependency: 'http',
    directory: 'lib/transport',
    examples: const {'interceptor': 'trace'},
    incompatible: const ['cubit'],
  );
  await _run(dart, ['analyze', '--fatal-infos'], project);
  await _run(dart, ['verify.dart'], project);
}

Future<void> _verifyProfileGenerators(
  Directory project,
  Future<String> Function(List<String>, {int expectedExit}) devkit, {
  required String dependency,
  required String directory,
  required Map<String, String> examples,
  required List<String> incompatible,
}) async {
  final before = _projectFileHashes(project);
  for (final type in incompatible) {
    final result = await devkit(['make', type, 'other'], expectedExit: 2);
    if (!result.contains('unavailable in profile')) {
      throw StateError('An incompatible generator type must be refused.');
    }
  }
  final manifest = File(p.join(project.path, 'pubspec.yaml'));
  final original = manifest.readAsStringSync();
  manifest.writeAsStringSync(
    original.replaceFirst('  $dependency:', '  # $dependency:'),
  );
  for (final entry in examples.entries) {
    final result = await devkit([
      'make',
      entry.key,
      entry.value,
    ], expectedExit: 2);
    if (!result.contains('runtime dependencies in pubspec.yaml: $dependency')) {
      throw StateError('Missing $dependency must block ${entry.key}.');
    }
  }
  manifest.writeAsStringSync(original);
  _verifyFileHashes(project, before);

  for (final MapEntry(key: type, value: name) in examples.entries) {
    await _verifyMake(
      project,
      devkit,
      type,
      name,
      '$directory/${name}_$type.dart',
    );
  }
}

Future<void> _verifyCustomGenerators(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('devkit.yaml', 'devkit.yaml'),
    ('command_receipt', 'templates/command_receipt'),
    ('desktop_panel', 'templates/desktop_panel'),
    ('summary', 'templates/summary'),
    ('custom_test.dart.txt', 'test/custom_test.dart'),
  ]);
  await _verifyMake(
    project,
    devkit,
    'command_receipt',
    'logout',
    'lib/features/logout/data/models/logout_receipt.dart',
  );
  await _verifyMake(
    project,
    devkit,
    'desktop_panel',
    'settings',
    'lib/features/settings/presentation/widgets/settings_desktop_panel.dart',
  );
  await _run(flutter, ['pub', 'get'], project);
  // Adopt the generated receipt as protected infrastructure only after
  // the project owns it. Subsequent generators must reuse the public type.
  File(p.join(project.path, 'devkit.yaml')).writeAsStringSync(
    File(p.join(fixtures.path, 'summary_config.yaml')).readAsStringSync(),
    mode: FileMode.append,
  );
  await _verifyPortableSummary(project, devkit);
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
}

Future<void> _verifyPortableSummary(
  Directory project,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const draft = 'drafts/summary.json';
  const source = 'templates/summary';
  const config = 'devkit.yaml';
  const version = '1.0.0';
  const create = [
    'generator',
    'create',
    'summary',
    draft,
    '--template',
    source,
    '--template-version',
    version,
    '--output',
    'lib/reports/{{name}}',
    '--naming',
    '{{name}}_summary.dart',
    '--compatible-profile',
    'minimal',
    '--input',
    'receipt_type',
    '--input',
    'receipt_import',
    '--post-check',
    'RECEIPT_NAME',
  ];
  final original = _projectFileHashes(project);
  final plan = jsonDecode(await devkit([...create, '--dry-run']))['data'];
  _verifyFileHashes(project, original);
  await devkit(create);
  final captured = {...original, draft: plan['sha256'][draft] as String};
  _verifyFileHashes(project, captured);

  const register = ['generator', 'import', draft];
  final review = jsonDecode(await devkit([...register, '--dry-run']))['data'];
  if (review['baseline_sha256'] != captured[config] ||
      review['generator_sha256'] != captured[draft]) {
    throw StateError('Import review does not match captured project files.');
  }
  List<String> approve(String digest) => [
    ...register,
    '--expect-baseline',
    review['baseline_sha256'] as String,
    '--expect-candidate',
    review['candidate_sha256'] as String,
    '--expect-generator',
    digest,
  ];
  await devkit(approve('0' * 64), expectedExit: 2);
  _verifyFileHashes(project, captured);
  final applied = jsonDecode(await devkit(approve(captured[draft]!)))['data'];
  final registered = _projectFileHashes(project);
  if (registered[config] != review['candidate_sha256'] ||
      registered[applied['backup']] != original[config] ||
      registered[draft] != captured[draft]) {
    throw StateError('Registration changed the draft, candidate or backup.');
  }

  // Prove the installed definition uses its own captured content.
  for (final path in [draft, source]) {
    File(p.join(project.path, path)).deleteSync();
  }
  final installed = _projectFileHashes(project);
  final validation = jsonDecode(
    await devkit(['generator', 'validate', 'summary']),
  )['data'];
  final template = validation['template'];
  if (validation['status'] != 'valid' ||
      template['template_version'] != version ||
      template['template_sha256'] != original[source]) {
    throw StateError('The registered summary lost its template pin.');
  }
  for (final (name, reason) in [
    ('other', 'post-check "RECEIPT_NAME"'),
    ('locked_receipt', 'protected path'),
  ]) {
    final result = jsonDecode(
      await devkit(['make', 'summary', name, '--journal'], expectedExit: 2),
    );
    if (!(result['message'] as String).contains(reason)) {
      throw StateError('Expected refusal for $reason.');
    }
    _verifyFileHashes(project, installed);
  }
  await _verifyMake(
    project,
    devkit,
    'summary',
    'logout_receipt',
    'lib/reports/logout_receipt/logout_receipt_summary.dart',
  );
}

Future<void> _verifyStarter(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  _copyFixtures(fixtures, project, [('pubspec.yaml.txt', 'pubspec.yaml')]);
  await devkit(['init']);
  final baseline = _projectFileHashes(project);
  const command = ['profile', 'scaffold', 'minimal', '--journal'];
  final preview = jsonDecode(await devkit([...command, '--dry-run']))['data'];
  _verifyFileHashes(project, baseline);
  final applied = jsonDecode(await devkit(command))['data'];
  if (applied['transaction_id'] is! String ||
      jsonEncode(preview['sha256']) != jsonEncode(applied['sha256'])) {
    throw StateError(
      'Expected a journaled minimal starter matching the preview.',
    );
  }
  final after = _projectFileHashes(project);
  final expected = {
    ...baseline,
    ...(preview['sha256'] as Map).cast<String, String>(),
  };
  if (expected.entries.any((e) => after[e.key] != e.value)) {
    throw StateError('Unexpected minimal starter bytes.');
  }
  await devkit(command, expectedExit: 2);
  await devkit(['l10n', 'validate'], expectedExit: 4);
  _verifyFileHashes(project, after);
  _copyFixtures(fixtures, project, [
    ('starter_ar.arb', 'lib/l10n/app_ar.arb'),
    ('starter_test.dart.txt', 'test/starter_test.dart'),
  ]);
  await devkit(['l10n', 'validate']);
  await _run(flutter, ['pub', 'get'], project);
  await _run(flutter, ['gen-l10n'], project);
  await _run(flutter, ['analyze', '--no-pub', 'lib/design', 'test'], project);
  // T-009e75: Flutter 3.50.1 itself emits two deprecated delegates.
  // Keep those diagnostics visible and reject any others, including infos.
  final diagnostics = await _run(Platform.resolvedExecutable, [
    'analyze',
    '--format=machine',
  ], project);
  final known = {'GlobalMaterialLocalizations', 'GlobalCupertinoLocalizations'};
  for (final row in const LineSplitter().convert(diagnostics)) {
    final fields = row.split('|');
    if (fields.length < 8 ||
        fields.first != 'INFO' ||
        fields[2] != 'DEPRECATED_MEMBER_USE' ||
        !p.equals(
          fields[3],
          p.join(project.path, 'lib/l10n/app_localizations.dart'),
        ) ||
        !known.remove(fields[7].split("'").elementAtOrNull(1))) {
      throw StateError('Unexpected starter diagnostic: $row');
    }
  }
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
}

Future<void> _verifyMinimalGenerators(
  Directory project,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const examples = {
    'model': 'inventory',
    'screen': 'inventory',
    'widget': 'app_button',
    'repository': 'properties',
    'datasource': 'properties',
    'service': 'notifications',
    'usecase': 'get_properties',
    'entity': 'property',
    'enum': 'property_status',
    'extension': 'string',
    'mixin': 'validation',
    'interface': 'payment_service',
    'mapper': 'user',
    'validator': 'email',
    'exception': 'network',
    'failure': 'network',
    'route': 'settings',
    'dialog': 'confirmation',
    'form': 'registration',
    'test': 'login',
    'feature': 'profile',
  };
  final types =
      (jsonDecode(await devkit(['make', 'list']))['data']['types'] as List)
          .cast<String>();
  if (types.length != examples.length ||
      !types.toSet().containsAll(examples.keys)) {
    throw StateError('Unexpected minimal generator catalog: $types');
  }
  for (final MapEntry(key: type, value: name) in examples.entries) {
    final output = switch (type) {
      'feature' => 'lib/features/$name/${name}_screen.dart',
      'test' => 'test/${name}_test.dart',
      _ => 'lib/$type/${name}_$type.dart',
    };
    await _verifyMake(
      project,
      devkit,
      type,
      name,
      output,
      arguments: type == 'enum'
          ? const ['--var', 'values=active,archived']
          : const [],
    );
  }
}

Future<void> _verifyMake(
  Directory project,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
  String type,
  String name,
  String output, {
  List<String> arguments = const [],
}) async {
  final make = ['make', type, name, ...arguments];
  final baseline = _projectFileHashes(project);
  final preview = jsonDecode(await devkit([...make, '--dry-run']))['data'];
  _verifyFileHashes(project, baseline);
  if ((preview['files'] as List).single != output) {
    throw StateError('Unexpected $type destination.');
  }
  final digest = preview['plan_sha256'] as String;
  final applied = jsonDecode(
    await devkit([...make, '--expect-plan', digest]),
  )['data'];
  if (applied['plan_sha256'] != digest) {
    throw StateError('Applied $type plan differs from its preview.');
  }
  final expected = {...baseline, output: preview['sha256'][output] as String};
  _verifyFileHashes(project, expected);
  await devkit(make, expectedExit: 2);
  _verifyFileHashes(project, expected);
}

Future<void> _verifyGreenhouse(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const core = 'lib/services/irrigation.dart';
  const barrel = 'lib/garden.dart';
  const output = 'lib/panels/panel_watering.dart';
  _copyFixtures(fixtures, project, [
    for (final name in [
      'pubspec.yaml',
      core,
      barrel,
      'test/watering_test.dart',
      'test/state_test.dart',
    ])
      ('$name.txt', name),
    ('profile.yaml', 'profile.yaml'),
  ]);
  Future<Map> data(List<String> args) async =>
      (jsonDecode(await devkit(args)) as Map)['data'] as Map;

  final manifest = _fileHash(File(p.join(project.path, 'pubspec.yaml')));
  await _run(flutter, ['pub', 'get'], project);
  await devkit(['profile', 'import', 'profile.yaml']);
  _copyFixtures(fixtures, project, [('devkit.yaml', 'devkit.yaml')]);
  await devkit(['profile', 'validate']);
  final discovery = await data(['core', 'validate']);
  Map roleFor(Map report, String name) => (report['roles'] as List)
      .cast<Map>()
      .singleWhere((r) => r['role'] == name);
  final provider = roleFor(discovery, 'queue_provider');
  if (provider['status'] != 'resolved' ||
      provider['required_variable_type'] !=
          'NotifierProvider<Irrigation, Set<String>>' ||
      provider['contract_id'] !=
          'package:greenhouse/services/irrigation.dart#irrigationProvider') {
    throw StateError('Expected the public irrigation provider.');
  }
  final role = roleFor(discovery, 'zone_controller');
  final method = (role['required_methods'] as List).single as Map;
  if (role['status'] != 'resolved' ||
      role['role'] != 'zone_controller' ||
      role['contract_id'] !=
          'package:greenhouse/services/irrigation.dart#Irrigation' ||
      role['required_static_fields']['zones'] != 'List<String>' ||
      method['name'] != 'setQueued' ||
      (method['parameters'] as List).length != 2) {
    throw StateError('Expected the pinned Riverpod controller contract.');
  }
  const make = ['make', 'panel', 'watering'];
  final pubspec = File(p.join(project.path, 'pubspec.yaml'));
  final original = pubspec.readAsStringSync();
  // Retain the resolved package graph to distinguish a direct declaration
  // from an incidental package available to the analyzer.
  pubspec.writeAsStringSync(
    original.replaceFirst('  flutter_riverpod:', '  # flutter_riverpod:'),
  );
  final missing = _projectFileHashes(project);
  final unavailable = await data(['generator', 'list']);
  final rejected = await devkit(make, expectedExit: 2);
  if ((unavailable['types'] as List).join(',') != 'notifier,provider' ||
      !rejected.contains(
        'requires runtime dependencies in pubspec.yaml: flutter_riverpod',
      )) {
    throw StateError(
      'A missing direct Riverpod dependency must block the panel.',
    );
  }
  _verifyFileHashes(project, missing);
  pubspec.writeAsStringSync(original);
  final before = _projectFileHashes(project);
  final available = await data(['make', 'list']);
  final protected = await devkit([
    'make',
    'panel',
    'settings',
  ], expectedExit: 2);
  if ((available['types'] as List).join(',') != 'notifier,panel,provider' ||
      !protected.contains('protected path: lib/panels/panel_settings.dart')) {
    throw StateError(
      'The profile must reserve the hand-written settings panel.',
    );
  }
  final preview = await data([...make, '--dry-run']);
  _verifyFileHashes(project, before);
  final approved = [...make, '--expect-plan', preview['plan_sha256'] as String];
  // Keep names, exports, methods and generated text fixed while changing
  // only the static field type or only the provider's declared type.
  final service = File(p.join(project.path, core));
  final contract = service.readAsStringSync();
  for (final (affected, changed) in [
    (
      'zone_controller',
      contract.replaceFirst(
        'static const zones = [',
        'static const zones = <Object>[',
      ),
    ),
    (
      'queue_provider',
      contract.replaceFirst(
        'final irrigationProvider =',
        'final Object irrigationProvider =',
      ),
    ),
  ]) {
    if (changed == contract) throw StateError('Missing fixture for $affected.');
    try {
      service.writeAsStringSync(changed);
      final drift = _projectFileHashes(project);
      final check = jsonDecode(
        await devkit(['core', 'validate'], expectedExit: 3),
      ) as Map;
      final report = check['data'] as Map;
      final controller = roleFor(report, 'zone_controller');
      final queue = roleFor(report, 'queue_provider');
      final expected = affected == 'zone_controller'
          ? controller['status'] == 'incompatible' &&
                (controller['static_field_mismatches'] as List).single ==
                    'zones' &&
                !controller.containsKey('signature_mismatches') &&
                queue['status'] == 'resolved'
          : queue['status'] == 'incompatible' &&
                queue['variable_type_mismatch'] == true &&
                controller['status'] == 'resolved';
      if (!expected) throw StateError('Expected isolated drift for $affected.');
      final refused =
          jsonDecode(await devkit(approved, expectedExit: 2)) as Map;
      if (!(refused['message'] as String).contains(
        'role "$affected" is incompatible',
      )) {
        throw StateError('Expected refusal of the incompatible panel plan.');
      }
      _verifyFileHashes(project, drift);
    } finally {
      service.writeAsStringSync(contract);
    }
    _verifyFileHashes(project, before);
  }

  // Withdraw only the provider from the copied barrel. Its declaration and
  // the controller must remain intact while the approved panel is rejected.
  final garden = File(p.join(project.path, barrel));
  final exports = garden.readAsStringSync();
  final restricted = exports.replaceFirst(', irrigationProvider', '');
  if (restricted == exports) throw StateError('Missing provider fixture.');
  try {
    garden.writeAsStringSync(restricted);
    final drift = _projectFileHashes(project);
    final check =
        jsonDecode(await devkit(['core', 'validate'], expectedExit: 3)) as Map;
    final report = check['data'] as Map;
    if (roleFor(report, 'zone_controller')['status'] != 'resolved' ||
        roleFor(report, 'queue_provider')['status'] != 'missing') {
      throw StateError('Only the provider export should be unavailable.');
    }
    for (final request in [
      approved,
      ['make', 'provider', 'settings', '--dry-run'],
    ]) {
      final refused = jsonDecode(await devkit(request, expectedExit: 2)) as Map;
      if (!(refused['message'] as String).contains(
        'role "queue_provider" is missing',
      )) {
        throw StateError('Expected a missing provider role.');
      }
      _verifyFileHashes(project, drift);
    }
  } finally {
    garden.writeAsStringSync(exports);
  }
  _verifyFileHashes(project, before);
  final applied = await data(approved);
  final current = _projectFileHashes(project);
  final source = File(p.join(project.path, output)).readAsStringSync();
  if (applied['plan_sha256'] != preview['plan_sha256'] ||
      current[output] != (preview['sha256'] as Map)[output] ||
      !source.contains("import 'package:greenhouse/garden.dart';") ||
      current[core] != before[core] ||
      current[barrel] != before[barrel]) {
    throw StateError('The panel must use the existing garden service.');
  }
  final validation = await data(['validate', '--fast']);
  final finding = (validation['findings'] as List).single as Map;
  if (finding['status'] != 'passed') {
    throw StateError('Panels cannot import private services.');
  }
  await _verifyProfileGenerators(
    project,
    devkit,
    dependency: 'riverpod',
    directory: 'lib/state',
    examples: const {'provider': 'settings', 'notifier': 'dashboard'},
    incompatible: const ['bloc', 'cubit'],
  );
  _verifyProfilePackages(project, manifest, const {
    'riverpod',
    'flutter_riverpod',
  });
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
}

Future<void> _verifyReadingRoom(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const core = 'lib/src/shelf.dart';
  const barrel = 'lib/reading_room.dart';
  const output = 'lib/views/saved_books_page.dart';
  const skill = 'skills/shelf-view/SKILL.md';
  _copyFixtures(fixtures, project, [
    for (final name in [
      'pubspec.yaml',
      core,
      barrel,
      skill,
      'test/shelf_test.dart',
      'test/state_test.dart',
    ])
      ('$name.txt', name),
    for (final name in ['devkit.yaml', 'profile.yaml', 'feature.yaml'])
      (name, name),
  ]);
  Future<Map> data(List<String> args) async =>
      (jsonDecode(await devkit(args)) as Map)['data'] as Map;

  final manifest = _fileHash(File(p.join(project.path, 'pubspec.yaml')));
  await _run(flutter, ['pub', 'get'], project);
  await devkit(['profile', 'import', 'profile.yaml']);
  const use = ['profile', 'use', 'reading-room', '1.0.0'];
  final initial = _projectFileHashes(project);
  final pin = await data([...use, '--dry-run']);
  _verifyFileHashes(project, initial);
  await devkit([
    ...use,
    for (final key in ['baseline', 'candidate', 'profile']) ...[
      '--expect-$key',
      pin['${key}_sha256'] as String,
    ],
  ]);
  await devkit(['profile', 'validate']);
  final types = (await data(['make', 'list']))['types'] as List;
  if (types.join(',') != 'bloc,cubit,feature') {
    throw StateError('Unexpected Reading Room generator catalog.');
  }
  final guidance = await data(['skill', 'validate', 'shelf-view']);
  if ((guidance['skills'] as List).length != 1) {
    throw StateError('The selected shelf guidance was not available.');
  }
  final discovery = await data(['core', 'validate']);
  final role = (discovery['roles'] as List).single as Map;
  if (role['status'] != 'resolved' ||
      role['role'] != 'reading_list' ||
      role['symbol'] != 'SavedTitles' ||
      role['contract_id'] !=
          'package:reading_room/src/shelf.dart#SavedTitles' ||
      (role['required_methods'] as List)
              .cast<Map>()
              .map((m) => m['name'])
              .join(',') !=
          'add,remove') {
    throw StateError(
      'The configured reading list must resolve to the shared Cubit.',
    );
  }

  await devkit(['feature', 'import', 'feature.yaml']);
  const make = ['make', 'feature', '--spec', 'feature.yaml', '--journal'];
  final before = _projectFileHashes(project);
  await devkit([...make, '--var', 'shelf_type=Unverified'], expectedExit: 2);
  final preview = await data([...make, '--dry-run']);
  _verifyFileHashes(project, before);
  final specification = preview['feature_specification'] as Map;
  if ((preview['files'] as List).single != output ||
      specification['type'] != 'curated_collection' ||
      specification['sha256'] != before['feature.yaml']) {
    throw StateError(
      'The preview must be bound to the selected feature draft.',
    );
  }
  final approved = [...make, '--expect-plan', preview['plan_sha256'] as String];
  // Change only the fixture's signature. The rendered import and class name
  // stay identical, so the contract gate must catch this before journaling.
  final shelf = File(p.join(project.path, core));
  final original = shelf.readAsStringSync();
  final changed = original.replaceFirst(
    'void remove(String title)',
    'void remove(String? title)',
  );
  if (changed == original) throw StateError('Missing shelf method fixture.');
  try {
    shelf.writeAsStringSync(changed);
    final drift = _projectFileHashes(project);
    final result =
        jsonDecode(await devkit(['core', 'validate'], expectedExit: 3)) as Map;
    final broken = (result['data']['roles'] as List).single as Map;
    if (broken['status'] != 'incompatible' ||
        (broken['signature_mismatches'] as List).single != 'remove') {
      throw StateError('Expected a shelf removal signature mismatch.');
    }
    final rejected = await devkit(approved, expectedExit: 2);
    if (!rejected.contains('incompatible')) {
      throw StateError('Expected refusal before publication.');
    }
    _verifyFileHashes(project, drift);
  } finally {
    shelf.writeAsStringSync(original);
  }
  _verifyFileHashes(project, before);
  final applied = await data(approved);
  final current = _projectFileHashes(project);
  final source = File(p.join(project.path, output)).readAsStringSync();
  if ((applied['feature_specification'] as Map)['type'] !=
          specification['type'] ||
      current[output] != (preview['sha256'] as Map)[output] ||
      current[output] != (applied['sha256'] as Map)[output] ||
      !source.contains("import 'package:reading_room/reading_room.dart';") ||
      source.contains('package:reading_room/src/') ||
      current[core] != initial[core] ||
      current[barrel] != initial[barrel]) {
    throw StateError(
      'The generated page must reuse the original public contract.',
    );
  }
  final receipt = await data([
    'transaction',
    'inspect',
    applied['transaction_id'] as String,
  ]);
  if (receipt['status'] != 'complete' ||
      (receipt['paths'] as List).single['status'] != 'matches') {
    throw StateError('The generated page needs a complete matching receipt.');
  }
  final validation = await data(['validate', '--fast']);
  final findings = (validation['findings'] as List).cast<Map>();
  if (findings.length != 2 ||
      findings.any((row) => row['status'] != 'passed')) {
    throw StateError('Both custom architecture rules must pass.');
  }
  await _verifyProfileGenerators(
    project,
    devkit,
    dependency: 'bloc',
    directory: 'lib/controllers',
    examples: const {'cubit': 'reading_progress', 'bloc': 'chapter_history'},
    incompatible: const ['provider', 'notifier'],
  );
  _verifyProfilePackages(project, manifest, const {'bloc'});
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
  final pending = await data(['feature', 'pending']);
  final item = (pending['enhancements'] as List).single as Map;
  if (item['name'] != 'saved_books' ||
      item['id'] != 'review_ordering' ||
      item['status'] != 'pending') {
    throw StateError('The ordering preference still needs a product decision.');
  }
}

Future<String> _verifyPreview(
  Directory project,
  Future<String> Function(List<String>) devkit,
) async {
  File file(String relative) =>
      File(p.joinAll([project.path, ...relative.split('/')]));

  const entrypoint = 'tool/devkit_preview/catalog/inventory_preview.dart';
  const formEntrypoint =
      'tool/devkit_preview/catalog/inventory_form_preview.dart';
  const presentationEntrypoint =
      'tool/devkit_preview/catalog/inventory_presentation_preview.dart';
  const catalog = '.devkit/contracts/contract.json';
  const archive = 'contract.archive';
  const candidate = 'feature.v12.yaml';
  await devkit([
    'feature',
    'spec',
    'migrate',
    'feature.yaml',
    candidate,
    '--to',
    '12',
  ]);
  final spec = jsonDecode(file(candidate).readAsStringSync()) as Map;
  spec['apis'] = [
    {'id': 'list', 'contract': 'contract', 'operation': 'listItems'},
    {'id': 'form', 'contract': 'contract', 'operation': 'previewItem'},
  ];
  spec['design_requirements'] = [
    {
      'id': 'inventory_layout',
      'role': 'list',
      'requirement': 'Keep the approved inventory title visible.',
    },
  ];
  spec['pending_implementation'] = [
    {
      'id': 'bind_inventory',
      'requirement': 'Connect the approved inventory data source.',
    },
  ];
  file(candidate).writeAsStringSync(jsonEncode(spec));
  await devkit(['feature', 'import', candidate]);
  const active = '.devkit/features/catalog/inventory.yaml';
  const scaffold = 'lib/features/inventory/inventory_screen.dart';
  final sourceHash = _fileHash(file(active));
  final generated =
      jsonDecode(await devkit(['make', 'feature', '--spec', active]))['data']
          as Map;
  final generationSource = generated['feature_specification'] as Map;
  if (generationSource['schema_version'] != 12 ||
      generationSource['path'] != active ||
      generationSource['sha256'] != sourceHash ||
      generated['generation_scope'] != 'scaffold' ||
      generated['verification'] != 'pending' ||
      generated['sha256'][scaffold] != _fileHash(file(scaffold)) ||
      _fileHash(file(active)) != sourceHash) {
    throw StateError('Scaffold evidence did not match the active v12 feature.');
  }
  const presented = 'feature.presentation.yaml';
  file(presented).writeAsStringSync(
    jsonEncode({
      ...spec,
      'name': 'inventory_presentation',
      'apis': [
        {
          'id': 'list',
          'contract': 'contract',
          'operation': 'listPresentedItems',
        },
      ],
      'presentation': {
        'type': 'list',
        'title_field': 'count',
        'subtitle_field': 'label',
        'fields': {
          'access_token': {'visible': false},
        },
      },
    }),
  );
  await devkit(['feature', 'import', presented]);
  file('contract.yaml').renameSync(file(archive).path);

  final expected = _projectFileHashes(project);
  void verifyProject() => _verifyFileHashes(project, expected);

  Map report(
    String text, {
    required bool dryRun,
    required String kind,
    required String output,
    required String operation,
    required String featureName,
    Map<String, String>? presentation,
    String? binding,
  }) {
    final data = (jsonDecode(text) as Map)['data'] as Map;
    final selection = data['feature'] as Map;
    final source = data['source'] as Map;
    final original = source['original_source'] as Map;
    final feature = '.devkit/features/catalog/$featureName.yaml';
    if (data['dry_run'] != dryRun ||
        data['entrypoint'] != output ||
        (data['files'] as List).single != output ||
        data['selection'] !=
            (binding == null ? 'caller_selected' : 'recorded_api_binding') ||
        data['api_binding'] != binding ||
        data['synthetic'] != true ||
        data['kind'] != kind ||
        jsonEncode(data['presentation']) != jsonEncode(presentation) ||
        jsonEncode(data['variants']) !=
            '{"theme":["light","dark"],"direction":["ltr","rtl"]}' ||
        selection['path'] != feature ||
        selection['sha256'] != _fileHash(file(feature)) ||
        selection['scope'] != 'catalog' ||
        selection['name'] != featureName ||
        source['path'] != catalog ||
        source['sha256'] != _fileHash(file(catalog)) ||
        source['operation'] != operation ||
        source['media_type'] != 'application/json' ||
        original['path'] != 'contract.yaml' ||
        original['sha256'] != _fileHash(file(archive))) {
      throw StateError('Unexpected preview selection or provenance.');
    }
    if (kind == 'list') {
      if (data['seed'] != 27 ||
          source['response_status'] != '200' ||
          jsonEncode(data['scenarios']) !=
              '["success","loading","empty","error","refresh_failure"]') {
        throw StateError('Unexpected list preview evidence.');
      }
    } else if (data['submission'] != 'simulated' ||
        data.containsKey('seed') ||
        source.containsKey('response_status') ||
        jsonEncode(data['scenarios']) != '["validation","success","error"]') {
      throw StateError('Unexpected form preview evidence.');
    }
    return data;
  }

  Future<void> generate(
    String kind,
    String output,
    String operation,
    List<String> options, {
    String featureName = 'inventory',
    Map<String, String>? presentation,
  }) async {
    final selectionArgs = ['preview', 'catalog', featureName];
    final explicit = [
      ...selectionArgs,
      '--contract',
      'contract',
      '--operation',
      operation,
      ...options,
    ];
    final recorded = [...selectionArgs, '--api-binding', kind, ...options];
    final outputFile = file(output);
    final parentBefore = FileSystemEntity.typeSync(outputFile.parent.path);
    final planned = report(
      await devkit(['--dry-run', ...explicit]),
      dryRun: true,
      kind: kind,
      output: output,
      operation: operation,
      featureName: featureName,
      presentation: presentation,
    );
    if (FileSystemEntity.typeSync(outputFile.parent.path) != parentBefore) {
      throw StateError('Preview dry run changed its output directory.');
    }
    verifyProject();
    final written = report(
      await devkit(recorded),
      dryRun: false,
      kind: kind,
      output: output,
      operation: operation,
      featureName: featureName,
      presentation: presentation,
      binding: kind,
    );
    final digest = _fileHash(outputFile);
    if ((planned['sha256'] as Map)[output] != digest ||
        (written['sha256'] as Map)[output] != digest) {
      throw StateError('Preview bytes differ from the planned artifact.');
    }
    expected[output] = digest;
    verifyProject();
  }

  await generate('list', entrypoint, 'listItems', [
    '--status',
    '200',
    '--seed',
    '27',
  ]);
  await generate('form', formEntrypoint, 'previewItem', ['--kind', 'form']);
  await generate(
    'list',
    presentationEntrypoint,
    'listPresentedItems',
    ['--status', '200', '--seed', '27', '--feature-presentation'],
    featureName: 'inventory_presentation',
    presentation: {
      'source': 'feature_specification',
      'title_field': 'count',
      'subtitle_field': 'label',
    },
  );
  if (file(formEntrypoint).readAsStringSync().contains('withheld_preview_')) {
    throw StateError('The form preview copied private source literals.');
  }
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

Future<String> _verifyLocalization(
  String flutter,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const template = 'lib/strings/messages_en.arb';
  const translation = 'lib/strings/messages_ar.arb';
  const headerPath = 'lib/strings/metadata/generated_header.txt';
  const headerMarker = '// DevKit localization smoke fixture header.';
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('l10n.yaml', 'l10n.yaml'),
    (template, template),
    (translation, translation),
    (headerPath, headerPath),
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
        (target['message_validation'] as Map)['placeholder_comparisons'] == 5,
    };
    if (!verified) {
      throw StateError('Localization report omitted expected $command checks.');
    }
    verifyCatalogBytes();
  }

  await devkit(['init']);
  // Resolve the real Flutter widget before selecting a message for extraction.
  // Pub may also generate initial accessors in this disposable fixture. Keep
  // them outside the project so first publication still starts on empty paths.
  const expectedOutputs = {
    'lib/strings/app_localizations.dart',
    'lib/strings/app_localizations_ar.dart',
    'lib/strings/app_localizations_en.dart',
  };
  await _run(flutter, ['pub', 'get'], project);
  for (final path in expectedOutputs) {
    final initial = File(p.join(project.path, path));
    if (initial.existsSync()) {
      initial.renameSync(p.join(project.parent.path, p.basename(path)));
    }
  }
  verifyCatalogBytes();
  const reviewSource = 'lib/review_title.dart';
  final title = File(p.join(project.path, reviewSource))
    ..writeAsStringSync(r'''
import 'package:flutter/widgets.dart';
Text reviewTitle(String name) => Text("Review for $name: {DevKit's note}");
''');
  bool containsReviewCopy(String evidence) =>
      evidence.contains('Review for') ||
      evidence.contains("DevKit's note") ||
      evidence.contains("DevKit''s note");

  final titleHash = _fileHash(title);
  final beforeSelection = _projectFileHashes(project);
  final audit = jsonDecode(
    await devkit([
      'l10n',
      'hardcoded',
      '--path',
      reviewSource,
    ], expectedExit: 4),
  ) as Map;
  final auditData = audit['data'] as Map;
  final selection = (auditData['candidates'] as List).single as Map;
  if ((auditData['gaps'] as List).isNotEmpty ||
      selection['widget'] != 'Text' ||
      selection['argument'] != 'data' ||
      selection['path'] != reviewSource ||
      containsReviewCopy(jsonEncode(audit))) {
    throw StateError('Expected a redacted, resolved Flutter interpolation.');
  }
  const candidatePath = 'new_message.json';
  final select = [
    'l10n',
    'extract',
    'reviewSummary',
    candidatePath,
    '--path',
    reviewSource,
    '--line',
    '${selection['line']}',
    '--column',
    '${selection['column']}',
  ];
  final proposed =
      (jsonDecode(await devkit([...select, '--dry-run'])) as Map)['data']
          as Map;
  _verifyFileHashes(project, beforeSelection);
  if (proposed['source_sha256'] != titleHash ||
      (proposed['placeholders'] as List).single != 'name' ||
      containsReviewCopy(jsonEncode(proposed))) {
    throw StateError('Extraction lost the resolved String argument.');
  }
  final publishedDraft = await devkit([
    ...select,
    '--expect-plan',
    proposed['plan_sha256'] as String,
  ]);
  if (containsReviewCopy(publishedDraft)) {
    throw StateError('Extraction reported the selected message text.');
  }
  final candidate = File(p.join(project.path, candidatePath));
  final extracted = jsonDecode(candidate.readAsStringSync()) as Map;
  if (_fileHash(candidate) != proposed['candidate_sha256'] ||
      extracted['reviewSummary'] != "Review for {name}: '{DevKit''s note}'" ||
      _fileHash(title) != titleHash) {
    throw StateError('Extracted candidate differs from the reviewed literal.');
  }
  verifyCatalogBytes();
  final candidateHash = _fileHash(candidate);
  final templateFile = File(p.join(project.path, template));
  const add = ['l10n', 'add', 'reviewSummary', candidatePath];
  final preview =
      (jsonDecode(await devkit([...add, '--dry-run'])) as Map)['data'] as Map;
  if (preview['path'] != template ||
      preview['baseline_sha256'] != _fileHash(templateFile) ||
      preview['candidate_sha256'] != candidateHash ||
      preview['status'] != 'proposed') {
    throw StateError('Unexpected reviewed localization add preview.');
  }
  verifyCatalogBytes();
  final applied =
      (jsonDecode(
            await devkit([
              ...add,
              '--expect-configuration',
              preview['configuration_sha256'] as String,
              '--expect-baseline',
              preview['baseline_sha256'] as String,
              '--expect-candidate',
              preview['candidate_sha256'] as String,
            ]),
          ) as Map)['data']
          as Map;
  final backup = File(p.join(project.path, applied['backup'] as String));
  if (applied['status'] != 'applied' ||
      _fileHash(templateFile) != preview['replacement_sha256'] ||
      _fileHash(candidate) != candidateHash ||
      base64Encode(backup.readAsBytesSync()) != catalogs[template]) {
    throw StateError(
      'Reviewed localization add did not preserve its evidence.',
    );
  }
  catalogs[template] = base64Encode(templateFile.readAsBytesSync());
  final missing = jsonDecode(
    await devkit([
      'l10n',
      'missing',
      '--include-untranslated',
    ], expectedExit: 3),
  ) as Map;
  final missingTarget =
      (((missing['data'] as Map)['targets'] as List).single as Map);
  if (missingTarget['path'] != translation ||
      (missingTarget['missing_keys'] as List).single != 'reviewSummary') {
    throw StateError(
      'The target catalog must retain the new untranslated key gap.',
    );
  }
  verifyCatalogBytes();

  const slotsPath = 'arabic_untranslated.json';
  const scaffold = ['l10n', 'scaffold', translation, slotsPath];
  final beforeDraft = _projectFileHashes(project);
  final slotsPlan =
      (jsonDecode(await devkit([...scaffold, '--dry-run'])) as Map)['data']
          as Map;
  _verifyFileHashes(project, beforeDraft);
  await devkit([
    ...scaffold,
    '--expect-plan',
    slotsPlan['plan_sha256'] as String,
  ]);
  final slotsFile = File(p.join(project.path, slotsPath));
  final slots = jsonDecode(slotsFile.readAsStringSync()) as Map;
  final entry = (slots['entries'] as List).single as Map;
  final placeholder = (entry['placeholders'] as List).single as Map;
  if (_fileHash(slotsFile) != slotsPlan['candidate_sha256'] ||
      slots['target_path'] != translation ||
      entry['key'] != 'reviewSummary' ||
      entry['status'] != 'untranslated' ||
      entry['reason'] != 'missing' ||
      !entry.containsKey('value') ||
      entry['value'] != null ||
      placeholder['name'] != 'name' ||
      placeholder['type'] != 'String') {
    throw StateError('Unexpected untranslated ARB draft.');
  }
  verifyCatalogBytes();

  final flutterVersion = jsonDecode(
    await _run(flutter, ['--version', '--machine'], project),
  ) as Map;
  final sdkRoot = flutterVersion['flutterRoot'];
  if (sdkRoot is! String || !p.isAbsolute(sdkRoot)) {
    throw StateError('Flutter version output omitted its installed SDK root.');
  }
  final beforeGeneration = _projectFileHashes(project);
  final previewResult = jsonDecode(
    await devkit(['l10n', 'generate', '--preview', '--flutter-sdk', sdkRoot]),
  ) as Map;
  final previewData = previewResult['data'] as Map;
  final outputFiles = (previewData['files'] as Map).cast<String, String>();
  final plan = previewData['plan_sha256'];
  final captured = (previewData['catalogs'] as List).cast<Map>();
  final catalogHashes = {
    for (final catalog in captured) catalog['path']: catalog['sha256'],
  };
  final sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
  if (previewData['status'] != 'previewed' ||
      plan is! String ||
      !sha256Pattern.hasMatch(plan) ||
      previewData['output_directory'] != 'lib/strings' ||
      previewData['configuration_sha256'] != beforeGeneration['l10n.yaml'] ||
      previewData['pubspec_sha256'] != beforeGeneration['pubspec.yaml'] ||
      previewData['header_file'] != headerPath ||
      previewData['header_file_sha256'] != beforeGeneration[headerPath] ||
      jsonEncode(previewResult).contains(headerMarker) ||
      !sha256Pattern.hasMatch(previewData['dart_sha256'] as String? ?? '') ||
      captured.length != catalogs.length ||
      catalogs.keys.any(
        (path) => catalogHashes[path] != beforeGeneration[path],
      ) ||
      outputFiles.length != expectedOutputs.length ||
      !outputFiles.keys.every(expectedOutputs.contains) ||
      !outputFiles.values.every(sha256Pattern.hasMatch) ||
      outputFiles.keys.any(beforeGeneration.containsKey)) {
    throw StateError('Unexpected localization generation preview evidence.');
  }
  _verifyFileHashes(project, beforeGeneration);

  final publish = [
    'l10n',
    'generate',
    '--flutter-sdk',
    sdkRoot,
    '--expect-plan',
    plan,
  ];
  final targetFile = File(p.joinAll([project.path, ...translation.split('/')]));
  final originalTranslation = targetFile.readAsBytesSync();
  final headerFile = File(p.joinAll([project.path, ...headerPath.split('/')]));
  for (final (file, original, suffix) in [
    (targetFile, originalTranslation, '\n'),
    (headerFile, headerFile.readAsBytesSync(), '// Stale fixture header.\n'),
  ]) {
    file.writeAsStringSync(suffix, mode: FileMode.append);
    final staleInputs = _projectFileHashes(project);
    await devkit(publish, expectedExit: 2);
    _verifyFileHashes(project, staleInputs);
    file.writeAsBytesSync(original);
    _verifyFileHashes(project, beforeGeneration);
  }

  final devkitConfig = File(p.join(project.path, 'devkit.yaml'));
  final originalConfig = devkitConfig.readAsStringSync();
  devkitConfig.writeAsStringSync(
    originalConfig.replaceFirst(
      'protected_paths: []',
      'protected_paths: ["lib/strings/app_localizations_ar.dart"]',
    ),
  );
  final protectedInputs = _projectFileHashes(project);
  final protected = jsonDecode(await devkit(publish, expectedExit: 2)) as Map;
  if (!(protected['message'] as String).contains('protected path')) {
    throw StateError('Publication did not report the protected destination.');
  }
  _verifyFileHashes(project, protectedInputs);
  devkitConfig.writeAsStringSync(originalConfig);

  await _run(flutter, ['gen-l10n'], project);
  void verifyOutputHashes() {
    for (final entry in outputFiles.entries) {
      final file = File(p.joinAll([project.path, ...entry.key.split('/')]));
      if (!file.existsSync() ||
          _fileHash(file) != entry.value ||
          !file.readAsStringSync().contains(headerMarker)) {
        throw StateError('Preview digest differs from generated ${entry.key}.');
      }
    }
  }

  verifyOutputHashes();

  final initialOutputs = [
    for (final path in outputFiles.keys)
      File(p.joinAll([project.path, ...path.split('/')])),
  ];
  for (final file in initialOutputs.skip(1)) {
    file.deleteSync();
  }
  final occupied = _projectFileHashes(project);
  await devkit(publish, expectedExit: 2);
  _verifyFileHashes(project, occupied);
  initialOutputs.first.deleteSync();

  final beforePublication = _projectFileHashes(project);
  final response = jsonDecode(await devkit(publish)) as Map;
  final published = response['data'] as Map;
  final transactionId = published['transaction_id'];
  final publishedFiles = (published['files'] as Map).cast<String, String>();
  if (published['status'] != 'published' ||
      published['plan_sha256'] != plan ||
      transactionId is! String ||
      transactionId.isEmpty ||
      publishedFiles.length != outputFiles.length ||
      outputFiles.entries.any(
        (entry) => publishedFiles[entry.key] != entry.value,
      )) {
    throw StateError(
      'Publication did not match the approved localization plan.',
    );
  }
  verifyOutputHashes();
  final actualPublication = _projectFileHashes(project)
    ..removeWhere(
      (path, _) => path.startsWith('.devkit/transactions/$transactionId/'),
    );
  final expectedPublication = {...beforePublication, ...outputFiles};
  if (actualPublication.length != expectedPublication.length ||
      expectedPublication.entries.any(
        (entry) => actualPublication[entry.key] != entry.value,
      )) {
    throw StateError('Localization publication changed an unplanned file.');
  }
  final transaction =
      (jsonDecode(await devkit(['transaction', 'inspect', transactionId]))
              as Map)['data']
          as Map;
  final paths = (transaction['paths'] as List).cast<Map>();
  if (transaction['status'] != 'complete' ||
      paths.length != outputFiles.length ||
      paths.any(
        (path) =>
            !outputFiles.containsKey(path['path']) ||
            path['recorded_created'] != true ||
            path['status'] != 'matches',
      )) {
    throw StateError(
      'Localization publication journal omitted completed files.',
    );
  }
  final compare = [
    'l10n',
    'generate',
    '--flutter-sdk',
    sdkRoot,
    '--from-transaction',
    transactionId,
    '--preview',
  ];
  Future<Map> comparePublication() async {
    final before = _projectFileHashes(project);
    final data = (jsonDecode(await devkit(compare)) as Map)['data'] as Map;
    _verifyFileHashes(project, before);
    if (data['status'] != 'previewed' ||
        data['scope'] != 'reviewed_flutter_regeneration' ||
        data['from_transaction'] != transactionId ||
        data['plan_sha256'] == plan ||
        outputFiles.entries.any(
          (entry) => (data['baseline_files'] as Map)[entry.key] != entry.value,
        )) {
      throw StateError('Publication comparison lost its baseline.');
    }
    return data;
  }

  final current = await comparePublication();
  if ((current['changed_files'] as List).isNotEmpty) {
    throw StateError('A fresh receipt should match identical generation.');
  }
  const localePath = 'lib/strings/app_localizations_ar.dart';
  final localeFile = File(p.join(project.path, localePath));
  final originalLocale = localeFile.readAsBytesSync();
  localeFile.writeAsStringSync('// local edit', mode: FileMode.append);
  final drift = _projectFileHashes(project);
  await devkit(compare, expectedExit: 2);
  _verifyFileHashes(project, drift);
  localeFile.writeAsBytesSync(originalLocale);
  final changedTranslation =
      jsonDecode(utf8.decode(originalTranslation)) as Map;
  changedTranslation['greeting'] = 'أهلًا، {name}!';
  targetFile.writeAsStringSync(jsonEncode(changedTranslation));
  final changed = await comparePublication();
  if ((changed['changed_files'] as List).single != localePath ||
      changed['plan_sha256'] == current['plan_sha256'] ||
      (changed['files'] as Map)[localePath] == outputFiles[localePath] ||
      (await comparePublication())['plan_sha256'] != changed['plan_sha256']) {
    throw StateError(
      'Expected a stable comparison for the changed Arabic output.',
    );
  }
  final refresh = compare.take(compare.length - 1).toList();
  final beforeStale = _projectFileHashes(project);
  await devkit([
    ...refresh,
    '--expect-plan',
    current['plan_sha256'] as String,
  ], expectedExit: 2);
  _verifyFileHashes(project, beforeStale);
  final refreshed =
      (jsonDecode(
            await devkit([
              ...refresh,
              '--expect-plan',
              changed['plan_sha256'] as String,
            ]),
          ) as Map)['data']
          as Map;
  final successor = refreshed['transaction_id'] as String;
  if (refreshed['status'] != 'refreshed' ||
      successor == transactionId ||
      _fileHash(localeFile) != (changed['files'] as Map)[localePath] ||
      _fileHash(File(p.join(project.path, refreshed['backup'] as String))) !=
          outputFiles[localePath] ||
      outputFiles.entries.any(
        (entry) =>
            entry.key != localePath &&
            _fileHash(File(p.join(project.path, entry.key))) != entry.value,
      )) {
    throw StateError(
      'The reviewed locale refresh lost its baseline or changed a sibling.',
    );
  }
  final updatedHashes = _projectFileHashes(project);
  final inspect = ['l10n', 'inspect-refresh', successor];
  final verified = (jsonDecode(await devkit(inspect)) as Map)['data'] as Map;
  if (verified['status'] != 'passed' ||
      verified['output_status'] != 'refreshed' ||
      verified['backup_status'] != 'original' ||
      verified['automatic_recovery'] != false) {
    throw StateError(
      'Refresh inspection did not match the reviewed publication.',
    );
  }
  await devkit(compare, expectedExit: 2);
  _verifyFileHashes(project, updatedHashes);
  targetFile.writeAsBytesSync(originalTranslation);
  final revert = [...refresh.take(refresh.length - 1), successor];
  final revertPlan =
      (jsonDecode(await devkit([...revert, '--preview'])) as Map)['data']
          as Map;
  if ((revertPlan['changed_files'] as List).single != localePath ||
      (revertPlan['files'] as Map)[localePath] != outputFiles[localePath]) {
    throw StateError(
      'Expected the successor to recognize the restored fixture.',
    );
  }
  final restored =
      (jsonDecode(
            await devkit([
              ...revert,
              '--expect-plan',
              revertPlan['plan_sha256'] as String,
            ]),
          ) as Map)['data']
          as Map;
  if (restored['status'] != 'refreshed' ||
      _fileHash(File(p.join(project.path, restored['backup'] as String))) !=
          (changed['files'] as Map)[localePath]) {
    throw StateError('Second reviewed refresh omitted the prior locale.');
  }
  final afterRestore = _projectFileHashes(project);
  final superseded =
      (jsonDecode(await devkit(inspect, expectedExit: 4)) as Map)['data']
          as Map;
  if (superseded['status'] != 'review_required' ||
      superseded['output_status'] != 'original' ||
      superseded['receipt_status'] != 'complete') {
    throw StateError('Superseded refresh evidence was misclassified.');
  }
  _verifyFileHashes(project, afterRestore);
  verifyCatalogBytes();
  verifyOutputHashes();

  final generated = File(
    p.join(project.path, 'lib/strings/app_localizations.dart'),
  );
  const usageScope = 'lib/scoped_usage.dart';
  final scopedUsage = File(p.join(project.path, usageScope))
    ..writeAsStringSync('''
import 'package:material_ui/material_ui.dart';

import 'strings/app_localizations.dart';
String scopedGreeting(AppLocalizations strings) => strings.greeting('Sam');
String scopedSummary(AppLocalizations strings) => strings.reviewSummary('Sam');

Widget scopedCopy(AppLocalizations strings) => Column(
  children: [
    const Text('Synthetic visible copy'),
    Text(strings.greeting('Sam')),
    const Tooltip(message: 'Synthetic tooltip', child: SizedBox()),
    const Text.rich(TextSpan(text: 'Synthetic rich text')),
    const TextField(decoration: InputDecoration(labelText: 'Synthetic label')),
  ],
);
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
      jsonEncode(data['used_keys']) != '["greeting","reviewSummary"]' ||
      jsonEncode(data['unused_candidates']) !=
          '["deliveryState","issuedOn","paidAmount","parcelCount"]' ||
      (data['references'] as List).length != 2 ||
      (data['references'] as List).cast<Map>().any(
        (reference) => reference['path'] != usageScope,
      ) ||
      base64Encode(generated.readAsBytesSync()) != generatedBytes ||
      base64Encode(scopedUsage.readAsBytesSync()) != usageBytes) {
    throw StateError(
      'Scoped usage did not match the real generated accessors.',
    );
  }
  final beforeHardcoded = _projectFileHashes(project);
  final hardcoded = jsonDecode(
    await devkit(['l10n', 'hardcoded', '--path', usageScope], expectedExit: 4),
  ) as Map;
  final hardcodedData = hardcoded['data'] as Map;
  final candidates = (hardcodedData['candidates'] as List).cast<Map>();
  final observedArguments = [
    for (final row in candidates) (row['widget'], row['argument']),
  ];
  const expectedArguments = [
    ('Text', 'data'),
    ('Tooltip', 'message'),
    ('TextSpan', 'text'),
    ('InputDecoration', 'labelText'),
  ];
  if (hardcodedData['candidate_count'] != expectedArguments.length ||
      (hardcodedData['gaps'] as List).isNotEmpty ||
      !expectedArguments.every(observedArguments.contains) ||
      candidates.any(
        (row) => row['path'] != usageScope || (row['line'] as int) < 1,
      ) ||
      jsonEncode(hardcoded).contains('Synthetic ')) {
    throw StateError(
      'Hardcoded string audit did not match real Flutter calls.',
    );
  }
  _verifyFileHashes(project, beforeHardcoded);
  final selectedText = candidates.singleWhere(
    (row) => row['widget'] == 'Text' && row['argument'] == 'data',
  );
  const draftPath = 'reviewed_visible_message.json';
  final extract = [
    'l10n',
    'extract',
    'visibleCopy',
    draftPath,
    '--path',
    usageScope,
    '--line',
    '${selectedText['line']}',
    '--column',
    '${selectedText['column']}',
  ];
  final extraction =
      (jsonDecode(await devkit([...extract, '--dry-run'])) as Map)['data']
          as Map;
  _verifyFileHashes(project, beforeHardcoded);
  final created =
      (jsonDecode(
            await devkit([
              ...extract,
              '--expect-plan',
              extraction['plan_sha256'] as String,
            ]),
          ) as Map)['data']
          as Map;
  final draft = File(p.join(project.path, draftPath));
  if (created['status'] != 'created' ||
      _fileHash(draft) != extraction['candidate_sha256'] ||
      (jsonDecode(draft.readAsStringSync()) as Map)['visibleCopy'] !=
          'Synthetic visible copy' ||
      extraction['source_sha256'] != _fileHash(scopedUsage)) {
    throw StateError('Reviewed ARB extraction did not preserve its evidence.');
  }
  await devkit(['l10n', 'add', 'visibleCopy', draftPath, '--dry-run']);
  verifyCatalogBytes();
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, ['test', '--no-pub', '--reporter', 'expanded'], project);
  verifyCatalogBytes();
  if (_fileHash(title) != titleHash ||
      _fileHash(slotsFile) != slotsPlan['candidate_sha256']) {
    throw StateError('The selected Dart source or untranslated draft changed.');
  }
  final unresolved =
      jsonDecode(await devkit(['l10n', 'missing'], expectedExit: 3)) as Map;
  final unresolvedTarget =
      (((unresolved['data'] as Map)['targets'] as List).single as Map);
  if (unresolvedTarget['path'] != translation ||
      (unresolvedTarget['missing_keys'] as List).single != 'reviewSummary') {
    throw StateError('Runtime fallback must leave translation work open.');
  }
  verifyCatalogBytes();
  verifyOutputHashes();
  // Extend the disposable fixture only after the base-language gates pass.
  _copyFixtures(fixtures, project, [
    ('regional_test.dart.txt', 'test/regional_test.dart'),
    for (final locale in [
      'ar_EG',
      'en_GB',
      'fil',
      'fil_PH',
      'gsw',
      'gsw_CH',
      'zh',
      'zh_Hant',
      'zh_Hant_TW',
    ])
      ('lib/strings/messages_$locale.arb', 'lib/strings/messages_$locale.arb'),
  ]);
  final beforeRegional = _projectFileHashes(project);
  final missingWithParents =
      (jsonDecode(
            await devkit([
              'l10n',
              'missing',
              '--include-inherited',
            ], expectedExit: 3),
          ) as Map)['data']
          as Map;
  final details = (missingWithParents['targets'] as List).cast<Map>();
  for (final (locale, key, parent) in [
    ('en_GB', 'issuedOn', 'en'),
    ('ar_EG', 'issuedOn', 'ar'),
    ('fil_PH', 'issuedOn', 'fil'),
    ('gsw_CH', 'issuedOn', 'gsw'),
    ('zh_Hant', 'issuedOn', 'zh'),
    ('zh_Hant_TW', 'greeting', 'zh_Hant'),
  ]) {
    final item = details.singleWhere((row) => row['locale'] == locale);
    final evidence = item['inheritance'] as Map;
    if (evidence['status'] != 'complete' ||
        !(item['missing_keys'] as List).contains(key) ||
        !(evidence['entries'] as List).cast<Map>().any(
          (row) => row['key'] == key && row['from_locale'] == parent,
        )) {
      throw StateError('Expected the direct gap in $locale to name $parent.');
    }
  }
  _verifyFileHashes(project, beforeRegional);
  final regional =
      (jsonDecode(
            await devkit([
              'l10n',
              'generate',
              '--preview',
              '--flutter-sdk',
              sdkRoot,
            ]),
          ) as Map)['data']
          as Map;
  _verifyFileHashes(project, beforeRegional);
  final regionalOutputs = (regional['files'] as Map).cast<String, String>();
  const expectedRegional = {
    ...expectedOutputs,
    'lib/strings/app_localizations_fil.dart',
    'lib/strings/app_localizations_gsw.dart',
    'lib/strings/app_localizations_zh.dart',
  };
  if (jsonEncode(regional['locales']) !=
          '["ar","ar_EG","en","en_GB","fil","fil_PH","gsw","gsw_CH","zh","zh_Hant","zh_Hant_TW"]' ||
      regionalOutputs.length != expectedRegional.length ||
      !expectedRegional.every(regionalOutputs.containsKey)) {
    throw StateError(
      'Expected eleven locale identities in six generated files.',
    );
  }
  await _run(flutter, ['gen-l10n'], project);
  for (final entry in regionalOutputs.entries) {
    if (_fileHash(File(p.join(project.path, entry.key))) != entry.value) {
      throw StateError('Regional output differs from the SDK at ${entry.key}.');
    }
  }
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, [
    'test',
    '--no-pub',
    '--reporter',
    'expanded',
    'test/regional_test.dart',
  ], project);
  for (final path in beforeRegional.keys.where(
    (path) => path.endsWith('.arb'),
  )) {
    if (_fileHash(File(p.join(project.path, path))) != beforeRegional[path]) {
      throw StateError('A regional catalog changed during verification.');
    }
  }
  await _verifyAppliedTranslation(
    flutter,
    project,
    translation,
    regionalOutputs,
    devkit,
  );
  if (_fileHash(headerFile) != beforeGeneration[headerPath]) {
    throw StateError(
      'Localization tooling changed the configured header file.',
    );
  }
  return sdkRoot;
}

Future<void> _verifyUntranslatedReport(
  String flutter,
  String sdkRoot,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const source = 'lib/strings/messages_en.arb';
  const target = 'lib/strings/messages_ar.arb';
  const header = 'lib/strings/metadata/generated_header.txt';
  const locale = 'lib/strings/app_localizations_ar.dart';
  const reportPath = 'reports/localization/untranslated.json';
  const expectedFiles = {
    'lib/strings/app_localizations.dart',
    'lib/strings/app_localizations_en.dart',
    locale,
    reportPath,
  };
  File file(String relative) =>
      File(p.joinAll([project.path, ...relative.split('/')]));
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('l10n.yaml', 'l10n.yaml'),
    (source, source),
    (target, target),
    (header, header),
  ]);
  file('l10n.yaml').writeAsStringSync(
    'untranslated-messages-file: $reportPath\n',
    mode: FileMode.append,
  );
  final catalog = file(target);
  final messages = jsonDecode(catalog.readAsStringSync()) as Map;
  messages.remove('issuedOn');
  catalog.writeAsStringSync(jsonEncode(messages));
  await devkit(['init']);
  final baseline = _projectFileHashes(project);
  final report = file(reportPath);
  final generate = ['l10n', 'generate', '--flutter-sdk', sdkRoot];
  final preview =
      (jsonDecode(await devkit([...generate, '--preview'])) as Map)['data']
          as Map;
  final digests = (preview['files'] as Map).cast<String, String>();
  if (preview['status'] != 'previewed' ||
      preview['untranslated_report_file'] != reportPath ||
      digests.length != expectedFiles.length ||
      !expectedFiles.every(digests.containsKey) ||
      report.parent.existsSync()) {
    throw StateError(
      'Preview did not capture a read-only untranslated report.',
    );
  }
  _verifyFileHashes(project, baseline);

  final publish = [
    ...generate,
    '--expect-plan',
    preview['plan_sha256'] as String,
  ];
  final config = file('devkit.yaml');
  final originalConfig = config.readAsStringSync();
  config.writeAsStringSync(
    originalConfig.replaceFirst(
      'protected_paths: []',
      'protected_paths: ["$reportPath"]',
    ),
  );
  final protected = _projectFileHashes(project);
  final refused = jsonDecode(await devkit(publish, expectedExit: 2)) as Map;
  if (!(refused['message'] as String).contains('protected path')) {
    throw StateError('Publication did not protect the report destination.');
  }
  _verifyFileHashes(project, protected);
  config.writeAsStringSync(originalConfig);

  report.parent.createSync(recursive: true);
  report.writeAsStringSync('Occupied untranslated report.\n');
  final occupied = _projectFileHashes(project);
  await devkit(publish, expectedExit: 2);
  _verifyFileHashes(project, occupied);

  await _run(flutter, ['gen-l10n'], project);
  final direct = _projectFileHashes(project);
  if (digests.entries.any((entry) => direct[entry.key] != entry.value) ||
      jsonEncode(jsonDecode(report.readAsStringSync())) !=
          '{"ar":["issuedOn"]}') {
    throw StateError(
      'Direct Flutter report or Dart output differs from preview.',
    );
  }
  for (final path in expectedFiles) {
    file(path).deleteSync();
  }
  report.parent.deleteSync();
  report.parent.parent.deleteSync();
  _verifyFileHashes(project, baseline);

  final published = (jsonDecode(await devkit(publish)) as Map)['data'] as Map;
  final transaction = published['transaction_id'];
  if (published['status'] != 'published' ||
      published['untranslated_report_file'] != reportPath ||
      transaction is! String) {
    throw StateError('Reviewed report publication omitted its receipt.');
  }
  final actual = _projectFileHashes(project)
    ..removeWhere(
      (path, _) => path.startsWith('.devkit/transactions/$transaction/'),
    );
  final expected = {...baseline, ...digests};
  if (actual.length != expected.length ||
      expected.entries.any((entry) => actual[entry.key] != entry.value)) {
    throw StateError(
      'Report publication changed a file outside its reviewed output.',
    );
  }
  final publishedFiles = _projectFileHashes(project);
  final receipt =
      (jsonDecode(await devkit(['transaction', 'inspect', transaction]))
              as Map)['data']
          as Map;
  final paths = (receipt['paths'] as List).cast<Map>();
  if (receipt['status'] != 'complete' ||
      paths.length != expectedFiles.length ||
      paths.any(
        (entry) =>
            !expectedFiles.contains(entry['path']) ||
            entry['recorded_created'] != true ||
            entry['status'] != 'matches',
      )) {
    throw StateError(
      'Report publication receipt omitted a generated artifact.',
    );
  }
  List<String> refresh(String prior) => [
    ...generate,
    '--from-transaction',
    prior,
  ];
  Future<Map> compare(String prior) async {
    final before = _projectFileHashes(project);
    final response =
        (jsonDecode(await devkit([...refresh(prior), '--preview']))
                as Map)['data']
            as Map;
    _verifyFileHashes(project, before);
    if (response['status'] != 'previewed' ||
        response['untranslated_report_file'] != reportPath ||
        (response['baseline_files'] as Map)[reportPath] !=
            digests[reportPath]) {
      throw StateError('Refresh comparison lost the recorded report baseline.');
    }
    return response;
  }

  List<String> applyRefresh(String prior, Map plan) => [
    ...refresh(prior),
    '--expect-plan',
    plan['plan_sha256'] as String,
  ];
  final unchanged = await compare(transaction);
  if ((unchanged['changed_files'] as List).isNotEmpty ||
      (unchanged['files'] as Map)[reportPath] != digests[reportPath]) {
    throw StateError(
      'A new receipt should compare unchanged with direct generation.',
    );
  }
  final originalReport = report.readAsBytesSync();
  report.writeAsStringSync('\n', mode: FileMode.append);
  final drift = _projectFileHashes(project);
  final rejected = jsonDecode(
    await devkit(applyRefresh(transaction, unchanged), expectedExit: 2),
  ) as Map;
  if (!(rejected['message'] as String).contains(reportPath)) {
    throw StateError('Refresh did not detect drift in the recorded report.');
  }
  _verifyFileHashes(project, drift);
  report.writeAsBytesSync(originalReport);
  _verifyFileHashes(project, publishedFiles);

  messages['greeting'] = 'أهلًا وسهلًا، {name}!';
  catalog.writeAsStringSync(jsonEncode(messages));
  final changedLocale = await compare(transaction);
  final reviewedFiles = changedLocale['files'] as Map;
  if ((changedLocale['changed_files'] as List).single != locale ||
      reviewedFiles[reportPath] != digests[reportPath] ||
      reviewedFiles[locale] == digests[locale]) {
    throw StateError(
      'The translated greeting should only change Arabic Dart output.',
    );
  }
  final beforeRefresh = _projectFileHashes(project);
  final refreshed =
      (jsonDecode(await devkit(applyRefresh(transaction, changedLocale)))
              as Map)['data']
          as Map;
  final successor = refreshed['transaction_id'] as String;
  final afterRefresh = _projectFileHashes(project);
  if (refreshed['status'] != 'refreshed' ||
      successor == transaction ||
      afterRefresh[locale] != reviewedFiles[locale] ||
      afterRefresh[refreshed['backup']] != beforeRefresh[locale] ||
      beforeRefresh.entries.any(
        (entry) =>
            entry.key != locale && afterRefresh[entry.key] != entry.value,
      )) {
    throw StateError('Reviewed refresh changed a report or another sibling.');
  }
  final inspection =
      (jsonDecode(await devkit(['l10n', 'inspect-refresh', successor]))
              as Map)['data']
          as Map;
  if (inspection['status'] != 'passed' ||
      inspection['backup_status'] != 'original' ||
      (inspection['siblings'] as Map)[reportPath] != 'original') {
    throw StateError('Refresh inspection omitted the unchanged report.');
  }
  _verifyFileHashes(project, afterRefresh);
  await _run(flutter, ['gen-l10n'], project);
  _verifyFileHashes(project, afterRefresh);

  messages['issuedOn'] = 'بتاريخ {date}';
  catalog.writeAsStringSync(jsonEncode(messages));
  final reportChanged = await compare(successor);
  final updatedPaths = (reportChanged['changed_files'] as List).toSet();
  if (updatedPaths.length != 2 ||
      !updatedPaths.containsAll([locale, reportPath]) ||
      (reportChanged['files'] as Map)[reportPath] !=
          sha256.convert(utf8.encode('{}')).toString()) {
    throw StateError('Comparison omitted the changed untranslated report.');
  }
  final beforeRefusal = _projectFileHashes(project);
  await devkit(applyRefresh(successor, reportChanged), expectedExit: 2);
  await devkit([
    ...refresh(successor),
    '--only-locale-file',
    locale,
    '--preview',
  ], expectedExit: 2);
  _verifyFileHashes(project, beforeRefusal);
}

Future<void> _verifySelectedLocaleRefresh(
  String flutter,
  String sdkRoot,
  Directory project,
  Directory fixtures,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const arabic = 'lib/strings/app_localizations_ar.dart';
  const english = 'lib/strings/app_localizations_en.dart';
  const report = 'reports/untranslated.json';
  _copyFixtures(fixtures, project, [
    ('pubspec.yaml.txt', 'pubspec.yaml'),
    ('l10n.yaml', 'l10n.yaml'),
    for (final name in [
      'metadata/generated_header.txt',
      'messages_en.arb',
      'messages_ar.arb',
      'messages_en_GB.arb',
    ])
      ('lib/strings/$name', 'lib/strings/$name'),
  ]);
  File file(String path) => File(p.join(project.path, path));
  file('l10n.yaml').writeAsStringSync(
    'untranslated-messages-file: $report\n',
    mode: FileMode.append,
  );
  await devkit(['init']);
  final generate = ['l10n', 'generate', '--flutter-sdk', sdkRoot];
  Future<Map> data(List<String> args) async =>
      (jsonDecode(await devkit(args)) as Map)['data'] as Map;
  Future<Map> preview(List<String> command) async {
    final before = _projectFileHashes(project);
    final plan = await data([...command, '--preview']);
    _verifyFileHashes(project, before);
    if (plan['status'] != 'previewed') {
      throw StateError('Expected a read-only generation preview.');
    }
    return plan;
  }

  List<String> approve(List<String> command, Map plan) => [
    ...command,
    '--expect-plan',
    plan['plan_sha256'] as String,
  ];
  List<String> compare(Map publication) => [
    ...generate,
    '--from-transaction',
    publication['transaction_id'] as String,
  ];
  final published = await data(approve(generate, await preview(generate)));
  final baseline = (published['files'] as Map).cast<String, String>();
  // Regional subclasses share their base language's generated file. Keep
  // the template intact so Flutter's generated API documentation is stable.
  for (final (locale, greeting) in [
    ('ar', 'أهلًا، {name}!'),
    ('en_GB', 'Hello there, {name}!'),
  ]) {
    final catalog = file('lib/strings/messages_$locale.arb');
    final messages = jsonDecode(catalog.readAsStringSync()) as Map;
    messages['greeting'] = greeting;
    catalog.writeAsStringSync(jsonEncode(messages));
  }
  final refresh = compare(published);
  final all = await preview(refresh);
  final generated = (all['files'] as Map).cast<String, String>();
  final changed = all['changed_files'] as List;
  if (changed.length != 2 ||
      !changed.toSet().containsAll([arabic, english]) ||
      baseline[report] == null ||
      generated[report] != baseline[report]) {
    throw StateError('Expected two changed locales with an unchanged report.');
  }
  final selectArabic = [...refresh, '--only-locale-file', arabic];
  final selectEnglish = [...refresh, '--only-locale-file', english];
  final first = await preview(selectArabic);
  final alternative = await preview(selectEnglish);
  final intermediate = {...baseline, arabic: generated[arabic]!};
  bool same(Map actual, Map expected) =>
      actual.length == expected.length &&
      expected.entries.every((entry) => actual[entry.key] == entry.value);
  if (first['plan_sha256'] == alternative['plan_sha256'] ||
      first['selected_locale_file'] != arabic ||
      (first['changed_files'] as List).single != arabic ||
      (first['remaining_files'] as List).single != english ||
      !same(first['files'] as Map, intermediate) ||
      !same(first['generated_files'] as Map, generated)) {
    throw StateError('The reviewed selection lost the deferred English file.');
  }
  final before = _projectFileHashes(project);
  await devkit(approve(refresh, all), expectedExit: 2);
  await devkit(approve(selectEnglish, first), expectedExit: 2);
  _verifyFileHashes(project, before);
  final applied = await data(approve(selectArabic, first));
  final after = _projectFileHashes(project);
  if (applied['status'] != 'refreshed' ||
      applied['selected_locale_file'] != arabic ||
      (applied['remaining_files'] as List).single != english ||
      !same(applied['files'] as Map, intermediate) ||
      after[applied['backup']] != baseline[arabic] ||
      after[arabic] != generated[arabic] ||
      before.entries.any(
        (entry) => entry.key != arabic && after[entry.key] != entry.value,
      )) {
    throw StateError('Selected refresh did not isolate the Arabic change.');
  }
  final inspection = await data([
    'l10n',
    'inspect-refresh',
    applied['transaction_id'] as String,
  ]);
  if (inspection['status'] != 'passed' ||
      inspection['changed_path'] != arabic ||
      inspection['backup_status'] != 'original' ||
      (inspection['siblings'] as Map)[english] != 'original' ||
      (inspection['siblings'] as Map)[report] != 'original') {
    throw StateError('Selected refresh lost its backup or sibling evidence.');
  }
  _verifyFileHashes(project, after);
  final remaining = compare(applied);
  final last = await preview(remaining);
  if ((last['changed_files'] as List).single != english ||
      !same(last['baseline_files'] as Map, intermediate) ||
      !same(last['files'] as Map, generated)) {
    throw StateError('Only the deferred English file should remain.');
  }
  final finished = await data(approve(remaining, last));
  final finalHashes = _projectFileHashes(project);
  final current = await preview(compare(finished));
  if (finished['status'] != 'refreshed' ||
      finalHashes[finished['backup']] != baseline[english] ||
      after.entries.any(
        (entry) =>
            entry.key != english && finalHashes[entry.key] != entry.value,
      ) ||
      generated.entries.any((entry) => finalHashes[entry.key] != entry.value) ||
      (current['changed_files'] as List).isNotEmpty) {
    throw StateError('The completed refresh differs from staged generation.');
  }
  await _run(flutter, ['gen-l10n'], project);
  _verifyFileHashes(project, finalHashes);
}

Future<void> _verifyAppliedTranslation(
  String flutter,
  Directory project,
  String target,
  Map<String, String> regionalOutputs,
  Future<String> Function(List<String>, {int expectedExit}) devkit,
) async {
  const key = 'reviewSummary';
  const message = 'ملخص لـ {name}';
  const candidate = 'reviewed_arabic_translation.json';
  File file(String relative) =>
      File(p.joinAll([project.path, ...relative.split('/')]));
  file(candidate).writeAsStringSync(jsonEncode({key: message}));
  final baseline = _projectFileHashes(project);
  final preview =
      (jsonDecode(
            await devkit([
              'l10n',
              'review-translation',
              target,
              key,
              candidate,
            ]),
          ) as Map)['data']
          as Map;
  _verifyFileHashes(project, baseline);
  final outputHash = preview['replacement_sha256'];
  final plan = preview['plan_sha256'];
  if (preview['status'] != 'reviewed' ||
      preview['target_state'] != 'missing' ||
      outputHash is! String ||
      plan is! String) {
    throw StateError('Translation review omitted its target or output digest.');
  }
  final applied =
      (jsonDecode(
            await devkit([
              'l10n',
              'apply-translation',
              target,
              key,
              candidate,
              '--expect-plan',
              plan,
            ]),
          ) as Map)['data']
          as Map;
  final backup = applied['backup'];
  if (applied['status'] != 'applied' ||
      applied['replacement_sha256'] != outputHash ||
      backup is! String ||
      !backup.startsWith('.devkit/l10n-edits/') ||
      baseline.containsKey(backup)) {
    throw StateError(
      'Translation apply omitted its expected recovery evidence.',
    );
  }
  final expected = {...baseline, target: outputHash, backup: baseline[target]!};
  _verifyFileHashes(project, expected);
  final original = jsonDecode(file(backup).readAsStringSync()) as Map;
  final actual = jsonDecode(file(target).readAsStringSync()) as Map;
  if (jsonEncode(actual) != jsonEncode({...original, key: message})) {
    throw StateError('Translation apply changed unrelated ARB entries.');
  }

  final report =
      (jsonDecode(
            await devkit([
              'l10n',
              'missing',
              '--include-inherited',
            ], expectedExit: 3),
          ) as Map)['data']
          as Map;
  final targets = (report['targets'] as List).cast<Map>();
  final arabic = targets.singleWhere((row) => row['path'] == target);
  final egyptian = targets.singleWhere((row) => row['locale'] == 'ar_EG');
  final inherited = ((egyptian['inheritance'] as Map)['entries'] as List)
      .cast<Map>();
  if (arabic['missing_count'] != 0 ||
      !inherited.any(
        (row) => row['key'] == key && row['from_locale'] == 'ar',
      )) {
    throw StateError(
      'The reviewed translation did not reach its locale scope.',
    );
  }
  _verifyFileHashes(project, expected);

  await _run(flutter, ['gen-l10n'], project);
  final changed = regionalOutputs.entries
      .where((entry) => _fileHash(file(entry.key)) != entry.value)
      .map((entry) => entry.key)
      .toList();
  if (changed.length != 1 ||
      changed.single != 'lib/strings/app_localizations_ar.dart') {
    throw StateError('Flutter did not isolate regeneration to Arabic output.');
  }
  await _run(flutter, ['analyze', '--no-pub'], project);
  await _run(flutter, [
    'test',
    '--no-pub',
    '--reporter',
    'expanded',
    '--dart-define=DEVKIT_TRANSLATION_APPLIED=true',
    'test/widget_test.dart',
  ], project);
  for (final entry in expected.entries.where(
    (entry) => entry.key.endsWith('.arb') || entry.key == backup,
  )) {
    if (_fileHash(file(entry.key)) != entry.value) {
      throw StateError('Flutter changed a reviewed catalog or recovery file.');
    }
  }
}

Future<String> _run(
  String executable,
  List<String> args,
  Directory directory, {
  int expectedExit = 0,
}) async {
  stdout.writeln([executable, ...args].join(' '));
  final result = await Process.run(
    executable,
    args,
    workingDirectory: directory.path,
    runInShell: Platform.isWindows && executable.toLowerCase().endsWith('.bat'),
  );
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != expectedExit) {
    throw StateError(
      'Process exited with status ${result.exitCode}, expected $expectedExit.',
    );
  }
  return result.stdout as String;
}
