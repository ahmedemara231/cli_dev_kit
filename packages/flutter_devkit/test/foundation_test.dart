import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/flutter_devkit.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory directory;

  setUp(
    () => directory = Directory.systemTemp.createTempSync('devkit project '),
  );
  tearDown(() => directory.deleteSync(recursive: true));

  Future<(int, Map<String, dynamic>)> cli(
    List<String> args, {
    bool json = true,
  }) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', directory.path, if (json) '--json', ...args]);
    expect(errors.toString(), isEmpty);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    if (json) {
      expect(result['exit_code'], code);
      expect(result['operation_id'], isNotEmpty);
    }
    return (code, result);
  }

  test(
    'dry-run init previews without writing, then init discovers config',
    () async {
      final dryRun = await cli(['init', '--dry-run', '--non-interactive']);
      expect(dryRun.$1, 0);
      expect((dryRun.$2['data'] as Map)['files'], ['devkit.yaml']);
      expect(directory.listSync(), isEmpty);
      expect((await cli(['init'])).$1, 0);
      final nested = Directory(p.join(directory.path, 'lib', 'widgets'))
        ..createSync(recursive: true);
      final discovered = Project.find(start: nested);
      expect(discovered.path, directory.resolveSymbolicLinksSync());
      expect(discovered.config()['profile'], 'minimal');
    },
  );

  test('init preserves existing data and lists approved core roots', () async {
    Directory(p.join(directory.path, 'lib', 'shared'))
        .createSync(recursive: true);
    expect((await cli(['init', '--core-root', 'lib/shared'])).$1, 0);
    final file = File(p.join(directory.path, 'devkit.yaml'));
    final before = file.readAsStringSync();
    expect((await cli(['init'])).$1, 2);
    expect(file.readAsStringSync(), before);
    expect(Project.find(path: directory.path).config()['protected_paths'], [
      'lib/shared',
    ]);
  });

  test(
    'JSON errors keep YAML excerpts and credentials out of stdout',
    () async {
      File(p.join(directory.path, 'devkit.yaml'))
          .writeAsStringSync('token: [secret');
      final result = await cli(['config', 'validate']);
      expect(result.$1, 2);
      expect(result.$2['status'], 'invalid_yaml');
      expect(jsonEncode(result.$2), isNot(contains('secret')));
    },
  );

  test('documents reject non-finite YAML numbers before JSON output', () async {
    File(
      p.join(directory.path, 'devkit.yaml'),
    ).writeAsStringSync('schema_version: 1\nprofile: minimal\nvalue: .nan\n');
    final result = await cli(['config', 'show']);
    expect(result.$1, 2);
    expect(result.$2['message'], 'Document numbers must be finite.');
  });

  test(
    'config show redacts provider credentials in human and JSON output',
    () async {
      // The synthetic token shape is legal as a rule ID, while the display
      // marker is not. Config validation must still see the original ID.
      final fixtureRuleId = 'ghp_${'x' * 36}';
      final contents =
          '''
schema_version: 1
profile: minimal
protected_paths: [lib/shared]
rules:
  - id: $fixtureRuleId
    severity: info
    enforcement: manual
ai:
  enabled: true
  providers:
    - id: fixture_provider
      api_key: fixture_private_key
      api_key_env: DEVKIT_FIXTURE_API_KEY
      endpoint: https://fixture-link-user:fixture-link-pass@example.invalid/api
      headers:
        authorization: Bearer fixture_private_authorization
        accept: application/json
  fallback_endpoint: https://example.invalid/public
''';
      final file = File(p.join(directory.path, 'devkit.yaml'))
        ..writeAsStringSync(contents);
      for (final json in [false, true]) {
        final (code, report) = await cli(['config', 'show'], json: json);
        expect(code, 0);
        final config = (json ? report['data'] : report)['config'] as Map;
        expect(config['profile'], 'minimal');
        expect(config['protected_paths'], ['lib/shared']);
        expect((config['rules'] as List).single['id'], '<redacted>');
        final ai = config['ai'] as Map;
        expect(ai['enabled'], isTrue);
        expect(ai['fallback_endpoint'], 'https://example.invalid/public');
        final provider = (ai['providers'] as List).single as Map;
        expect(provider['id'], 'fixture_provider');
        expect(provider['api_key'], '<redacted>');
        expect(provider['api_key_env'], 'DEVKIT_FIXTURE_API_KEY');
        expect(provider['endpoint'], '<redacted>');
        expect(provider['headers'], {
          'authorization': '<redacted>',
          'accept': 'application/json',
        });
        final rendered = jsonEncode(report);
        for (final secret in [
          'fixture_private_key',
          'fixture_private_authorization',
          'fixture-link-user',
          'fixture-link-pass',
          fixtureRuleId,
        ]) {
          expect(rendered, isNot(contains(secret)));
        }
      }

      final (code, validated) = await cli(['config', 'validate']);
      expect(code, 0);
      expect(validated['data'], {'valid': true, 'schema_version': 1});
      expect(file.readAsStringSync(), contents);
    },
  );

  test('missing provider fails only when AI is required', () async {
    final doctor = await cli(['doctor', '--offline', '--no-ai']);
    expect(doctor.$1, 0);
    expect(doctor.$2['data']['ai'], 'unavailable');
    expect((await cli(['doctor', '--ai-required'])).$1, 5);
    expect((await cli(['doctor', '--ai-required', '--no-ai'])).$1, 2);
    final required = await cli(['ai', 'status', '--ai-required']);
    expect(required.$1, 5);
    expect(required.$2['status'], 'ai_unavailable');
  });

  test(
    'AI status reports the local inventory without inspecting providers',
    () async {
      const config = '''
schema_version: 1
profile: minimal
ai:
  enabled: true
  default_provider: private_provider_marker
  api_key_env: PRIVATE_DEVKIT_FIXTURE_KEY
  endpoint: https://example.invalid
''';
      final file = File(p.join(directory.path, 'devkit.yaml'))
        ..writeAsStringSync(config);

      await HttpOverrides.runZoned(
        () async {
          for (final (flags, mode, offline) in [
            (<String>[], 'auto', false),
            (['--offline'], 'auto', true),
            (['--no-ai'], 'no_ai', false),
            (['--offline', '--no-ai'], 'no_ai', true),
          ]) {
            final (code, output) = await cli(['ai', 'status', ...flags]);
            expect(code, 0);
            expect(output['data'], {
              'schema_version': 1,
              'mode': mode,
              'offline': offline,
              'adapters': <Object?>[],
            });
            final rendered = jsonEncode(output);
            for (final privateValue in [
              'private_provider_marker',
              'PRIVATE_DEVKIT_FIXTURE_KEY',
              'example.invalid',
            ]) {
              expect(rendered, isNot(contains(privateValue)));
            }
          }
        },
        createHttpClient: (_) =>
            throw StateError('AI status opened an HTTP client.'),
      );

      for (final args in [
        ['ai', 'unsupported'],
        ['ai', 'status', '--dry-run'],
      ]) {
        final (code, output) = await cli(args);
        expect(code, 2);
        expect(output['status'], 'invalid_input');
      }
      expect(file.readAsStringSync(), config);
      expect(directory.listSync().map((entry) => p.basename(entry.path)), [
        'devkit.yaml',
      ]);
    },
  );

  test(
    'preflight rejects traversal, protected paths and overlapping targets',
    () {
      final changes = CreateFiles(
        Project.find(path: directory.path),
        protectedPaths: ['lib/shared'],
      );
      for (final paths in [
        ['../outside.dart'],
        ['/absolute.dart'],
        ['lib/.git/config'],
        ['lib/a\\b.dart'],
        ['lib/shared/new.dart'],
        ['lib/file.dart', 'lib/File.dart'],
        ['lib/foo', 'lib/Foo/x.dart'],
      ]) {
        expect(() => changes.preflight(paths), throwsFormatException);
      }
      expect(directory.listSync(), isEmpty);
    },
  );

  test('preflight checks all conflicts before writing any files', () {
    final file = File(p.join(directory.path, 'existing.dart'))
      ..writeAsStringSync('keep');
    final changes = CreateFiles(Project.find(path: directory.path));
    expect(
      () => changes.apply({'a_new.dart': 'new', 'existing.dart': 'replace'}),
      throwsFormatException,
    );
    expect(directory.listSync().map((entity) => p.basename(entity.path)), [
      'existing.dart',
    ]);
    expect(file.readAsStringSync(), 'keep');
  });

  test('rejects alternative spellings of planned parent directories', () {
    final changes = CreateFiles(Project.find(path: directory.path));
    expect(
      () => changes.apply({
        'lib/Shared/first.dart': 'first',
        'lib/shared/second.dart': 'second',
      }),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Output directories differ only by case'),
        ),
      ),
    );
    expect(directory.listSync(), isEmpty);
    expect(
      changes.apply({
        'lib/shared/first.dart': 'first',
        'lib/shared/second.dart': 'second',
      }),
      ['lib/shared/first.dart', 'lib/shared/second.dart'],
    );
  });

  test(
    'a symbolic link inside a project cannot redirect output',
    () {
      final elsewhere = Directory.systemTemp.createTempSync('devkit-outside-');
      addTearDown(() => elsewhere.deleteSync(recursive: true));
      Link(p.join(directory.path, 'redirect')).createSync(elsewhere.path);
      final changes = CreateFiles(Project.find(path: directory.path));
      expect(
        () => changes.apply({'redirect/new.dart': 'new'}),
        throwsFormatException,
      );
      expect(elsewhere.listSync(), isEmpty);
    },
    skip: Platform.isWindows
        ? 'Windows symlink creation requires developer mode or elevation.'
        : false,
  );
}
