import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-init-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  void directory(String path) {
    Directory(p.joinAll([root.path, ...path.split('/')]))
        .createSync(recursive: true);
  }

  Future<({int code, String output, String errors, bool readInput})> run(
    List<String> args, {
    List<String> input = const [],
    bool terminal = true,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    var readInput = false;
    final stream = Stream<List<int>>.multi((controller) {
      readInput = true;
      for (final chunk in input) {
        controller.add(utf8.encode(chunk));
      }
      controller.close();
    });
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
      input: stream,
      terminalInput: terminal,
    ).run(['--project', root.path, ...args]);
    return (
      code: code,
      output: output.toString(),
      errors: errors.toString(),
      readInput: readInput,
    );
  }

  test(
    'suggests candidates and protects only explicitly selected roots',
    () async {
      File(p.join(root.path, 'pubspec.yaml'))
          .writeAsStringSync('name: fixture_app\n');
      directory('android');
      directory('lib/core');
      directory('lib/src/shared');
      directory('modules/reusable widgets');
      final result = await run(
        ['init', '--protect', 'lib/other'],
        input: ['lib/src/shared, modules/reusable ', 'widgets', '\r', '\n'],
      );
      expect(result.code, 0, reason: result.errors);
      expect(result.readInput, isTrue);
      final prompt = result.errors.indexOf('Enter project-relative');
      final suggestions = result.errors.indexOf('lib/core');
      expect(suggestions, greaterThanOrEqualTo(0));
      expect(prompt, greaterThan(suggestions));
      final discovery = result.errors.substring(0, suggestions);
      expect(discovery, contains('fixture_app'));
      expect(discovery, contains('android'));
      expect(discovery, contains('Flutter SDK'));
      expect(result.errors, contains('lib/src/shared'));
      final config = Project.find(path: root.path).config();
      expect(config['infrastructure_roots'], [
        'lib/src/shared',
        'modules/reusable widgets',
      ]);
      expect(config['protected_paths'], [
        'lib/src/shared',
        'modules/reusable widgets',
        'lib/other',
      ]);
    },
  );

  test(
    'observes local resource locations without parsing or adopting them',
    () async {
      for (final path in [
        'skills',
        '.devkit/skills',
        '.devkit/skill-versions',
        '.devkit/rule-versions',
        '.devkit/contracts',
        '.devkit/design',
        'lib/l10n',
      ]) {
        directory(path);
      }
      final l10n = File(p.join(root.path, 'l10n.yaml'))
        ..writeAsStringSync('invalid: [fixture');
      final result = await run(['init', '--json']);
      expect(result.code, 0, reason: result.errors);
      final data = (jsonDecode(result.output) as Map)['data'] as Map;
      expect((data['discovery'] as Map)['resource_locations'], {
        'skills': ['skills', '.devkit/skills', '.devkit/skill-versions'],
        'rules': ['.devkit/rule-versions'],
        'api_contracts': ['.devkit/contracts'],
        'design': ['.devkit/design'],
        'localization': ['l10n.yaml', 'lib/l10n'],
      });
      final config = Project.find(path: root.path).config();
      expect(config, {
        'schema_version': 1,
        'profile': 'minimal',
        'infrastructure_roots': [],
        'protected_paths': [],
      });
      expect(l10n.readAsStringSync(), 'invalid: [fixture');
    },
  );

  test('omits linked resources and paths with the wrong entry type', () async {
    final outside = Directory.systemTemp.createTempSync('devkit init outside ');
    addTearDown(() => outside.deleteSync(recursive: true));
    Directory(p.join(outside.path, 'contracts')).createSync();
    Link(p.join(root.path, '.devkit')).createSync(outside.path);
    directory('lib');
    Link(p.join(root.path, 'lib', 'l10n')).createSync(outside.path);
    directory('l10n.yaml');
    File(p.join(root.path, 'skills')).writeAsStringSync('regular file');
    final result = await run(['init', '--dry-run', '--json']);
    expect(result.code, 0, reason: result.errors);
    final data = (jsonDecode(result.output) as Map)['data'] as Map;
    expect(data['discovery'], isNot(contains('resource_locations')));
    expect(File(p.join(root.path, configurationFile)).existsSync(), isFalse);
  }, skip: Platform.isWindows);

  test(
    'observes installed profile identities without choosing a profile',
    () async {
      final source = File(p.join(root.path, 'profile.yaml'))
        ..writeAsStringSync('''
schema_version: 1
id: sample
version: 1.0.0
description: synthetic profile description
''');
      expect((await run(['profile', 'import', 'profile.yaml'])).code, 0);
      final bad = File(
        p.join(root.path, '.devkit', 'profiles', 'sample', '2.0.0.json'),
      )..writeAsStringSync('{"private_fixture":');
      for (final options in [
        <String>[],
        ['--profile', 'sample', '--profile-version', '1.0.0'],
      ]) {
        final result = await run(['init', '--dry-run', '--json', ...options]);
        expect(result.code, 0, reason: result.errors);
        final data = (jsonDecode(result.output) as Map)['data'] as Map;
        expect((data['discovery'] as Map)['installed_profiles'], {
          'status': 'partial',
          'profiles': [
            {'id': 'sample', 'version': '1.0.0'},
          ],
          'skipped': 1,
        });
        final config = data['config'] as Map;
        expect(config['profile'], options.isEmpty ? 'minimal' : 'sample');
        expect(config['profile_version'], options.isEmpty ? null : '1.0.0');
        expect(result.output, isNot(contains('synthetic profile description')));
        expect(result.output, isNot(contains('private_fixture')));
      }
      expect(source.existsSync(), isTrue);
      expect(bad.readAsStringSync(), '{"private_fixture":');
      expect(File(p.join(root.path, configurationFile)).existsSync(), isFalse);
    },
  );

  test('bounds installed profile discovery before summarizing it', () async {
    directory('.devkit/profiles');
    for (var index = 0; index < 129; index++) {
      directory('.devkit/profiles/sample_$index');
    }
    final result = await run(['init', '--dry-run', '--json']);
    expect(result.code, 0, reason: result.errors);
    final data = (jsonDecode(result.output) as Map)['data'] as Map;
    expect((data['discovery'] as Map)['installed_profiles'], {
      'status': 'unavailable',
      'reason': 'catalog_limit',
      'limit': 128,
    });
  });

  test('skips confirmation for JSON and dry runs', () async {
    const manifest = '''
name: fixture_app
dependencies:
  flutter:
    sdk: flutter
workspace: [packages/example]
''';
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(manifest);
    File(p.join(root.path, 'ios')).writeAsStringSync('Not a directory');
    directory('web');
    directory('lib/core');
    directory('packages/example');
    File(p.join(root.path, 'packages', 'example', 'pubspec.yaml'))
        .writeAsStringSync('name: example_member\nresolution: workspace\n');
    final preview = await run(['init', '--dry-run']);
    expect(preview.code, 0, reason: preview.errors);
    expect(preview.readInput, isFalse);
    expect(preview.errors, isEmpty);
    expect(File(p.join(root.path, 'devkit.yaml')).existsSync(), isFalse);
    final previewData = jsonDecode(preview.output) as Map;

    final machine = await run(['init', '--json']);
    expect(machine.code, 0, reason: machine.errors);
    expect(machine.readInput, isFalse);
    expect(machine.errors, isEmpty);
    final applied = (jsonDecode(machine.output) as Map)['data'] as Map;
    expect(applied['config'], previewData['config']);
    expect(applied['config']['infrastructure_roots'], isEmpty);
    expect(applied['config'], isNot(contains('discovery')));
    final discovery = applied['discovery'] as Map;
    expect(discovery, previewData['discovery']);
    expect(discovery['manifest'], {
      'status': 'available',
      'name': 'fixture_app',
      'flutter_sdk_declared': true,
      'workspace_declared': true,
      'workspace': {
        'status': 'available',
        'members': [
          {
            'path': 'packages/example',
            'status': 'observed',
            'name': 'example_member',
            'workspace_resolution_declared': true,
          },
        ],
        'unresolved_count': 0,
      },
    });
    expect(discovery['platform_directories'], ['web']);
    expect(discovery['infrastructure_candidates'], ['lib/core']);
    expect(discovery['flutter_sdk'], contains('status'));
    expect(
      File(p.join(root.path, 'pubspec.yaml')).readAsStringSync(),
      manifest,
    );
  });

  test(
    'reports bounded Dart SDK compatibility without changing init choices',
    () async {
      final pubspec = File(p.join(root.path, 'pubspec.yaml'));
      for (final (input, status, constraint) in [
        ('any', 'compatible', 'any'),
        ('>=999.0.0', 'incompatible', '>=999.0.0'),
        ('unparsed_fixture_constraint', 'unavailable', null),
      ]) {
        pubspec.writeAsStringSync(
          'name: fixture\nenvironment:\n  sdk: "$input"\n',
        );
        final result = await run(['init', '--dry-run', '--json']);
        expect(result.code, 0, reason: result.errors);
        expect(result.errors, isEmpty);
        final data = (jsonDecode(result.output) as Map)['data'] as Map;
        final discovery = data['discovery'] as Map;
        expect(discovery['dart_sdk_version'], Project.runningDartVersion);
        expect((discovery['manifest'] as Map)['dart_sdk'], {
          'status': status,
          if (constraint != null) 'constraint': constraint,
        });
        if (constraint == null) expect(result.output, isNot(contains(input)));
        expect(data['config']['profile'], 'minimal');
        expect(
          File(p.join(root.path, configurationFile)).existsSync(),
          isFalse,
        );
      }
    },
  );

  test('initializes without surfacing malformed manifest text', () async {
    const hiddenMarker = 'hidden_invalid_manifest_payload';
    const manifest = 'name: [$hiddenMarker\n';
    final pubspec = File(p.join(root.path, 'pubspec.yaml'))
      ..writeAsStringSync(manifest);
    final result = await run(['init', '--json']);
    expect(result.code, 0, reason: result.errors);
    expect(result.readInput, isFalse);
    expect(result.errors, isEmpty);
    expect(result.output, isNot(contains(hiddenMarker)));
    final data = (jsonDecode(result.output) as Map)['data'] as Map;
    expect(
      data['discovery']['manifest'],
      containsPair('status', 'unavailable'),
    );
    expect(data['discovery']['manifest'], isNot(contains('name')));
    expect(pubspec.readAsStringSync(), manifest);
  });

  test('explicit roots bypass prompting in noninteractive mode', () async {
    directory('lib/core');
    directory('lib/shared');
    final result = await run(
      ['init', '--non-interactive', '--core-root', 'lib/shared'],
      input: ['lib/core\n'],
    );
    expect(result.code, 0, reason: result.errors);
    expect(result.readInput, isFalse);
    expect(Project.find(path: root.path).config()['protected_paths'], [
      'lib/shared',
    ]);
  });

  test(
    'unattended input does not silently opt in to suggested roots',
    () async {
      directory('lib/core');
      final result = await run(
        ['init'],
        terminal: false,
        input: ['lib/core\n'],
      );
      expect(result.code, 0, reason: result.errors);
      expect(result.readInput, isFalse);
      expect(
        Project.find(path: root.path).config()['infrastructure_roots'],
        isEmpty,
      );
    },
  );

  test('noninteractive flag keeps the terminal prompts off', () async {
    directory('lib/core');
    final result = await run(
      ['init', '--non-interactive'],
      input: ['lib/core\n'],
    );
    expect(result.code, 0, reason: result.errors);
    expect(result.readInput, isFalse);
    expect(result.errors, isEmpty);
  });

  test('blank and invalid selections never auto-apply suggestions', () async {
    directory('lib/core');
    final invalid = await run(['init'], input: ['../outside\n']);
    expect(invalid.code, 2);
    expect(File(p.join(root.path, 'devkit.yaml')).existsSync(), isFalse);
    final skipped = await run(['init'], input: ['\n']);
    expect(skipped.code, 0, reason: skipped.errors);
    expect(
      Project.find(path: root.path).config()['infrastructure_roots'],
      isEmpty,
    );
  });

  test(
    'EOF cannot confirm a selection without a complete line ending',
    () async {
      directory('lib/core');
      final config = File(p.join(root.path, 'devkit.yaml'));
      for (final input in const <List<String>>[
        [],
        ['lib/co', 're'],
        ['lib/core', '\r'],
      ]) {
        final result = await run(['init'], input: input);
        expect(result.code, 130, reason: result.errors);
        expect(result.readInput, isTrue);
        expect(result.output, isEmpty);
        expect(result.errors, contains('selection was confirmed'));
        expect(config.existsSync(), isFalse);
      }

      final confirmed = await run(['init'], input: ['lib/co', 're', '\n']);
      expect(confirmed.code, 0, reason: confirmed.errors);
      expect(Project.find(path: root.path).config()['infrastructure_roots'], [
        'lib/core',
      ]);
    },
  );
}
