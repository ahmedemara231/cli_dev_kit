import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const scaffold = ['profile', 'scaffold', 'minimal'];
  const name = 'name: starter_demo\n';
  const flutter = '  flutter: {sdk: flutter}\n';
  const flutterTest = '  flutter_test: {sdk: flutter}\n';
  const runtime = 'dependencies:\n$flutter';
  const development = 'dev_dependencies:\n$flutterTest';
  const manifest = '$name$runtime$development';
  const outputs = [
    'DEVKIT_STARTER.md',
    'l10n.yaml',
    'lib/design/app_tokens.dart',
    'lib/l10n/app_en.arb',
    'test/app_tokens_test.dart',
  ];

  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-starter-'));
  tearDown(() => root.deleteSync(recursive: true));

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));

  void write(String relative, String content) {
    final target = file(relative);
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(content);
  }

  Map<String, String> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.toUri(p.relative(entry.path, from: root.path)).path: switch (entry) {
        File() => base64Encode(entry.readAsBytesSync()),
        Directory() => 'directory',
        Link() => entry.targetSync(),
        _ => throw StateError('Unexpected fixture entry type.'),
      },
  };

  Future<Map<String, dynamic>> run(List<String> command, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: '$command returned $result');
    expect(result['exit_code'], expected);
    return result;
  }

  Future<void> expectRefusal([List<String> command = scaffold]) async {
    final before = snapshot();
    for (final args in [
      [...command, '--dry-run'],
      command,
    ]) {
      await run(args, 2);
      expect(snapshot(), before, reason: args.join(' '));
    }
  }

  test('creates only the five previewed files with matching digests', () async {
    write('pubspec.yaml', manifest);
    write('pubspec.lock', '# preserve the existing lockfile\r\n');
    write('lib/main.dart', 'void main() {}\n');
    write('test/existing_test.dart', '// Existing test suite.\n');
    await run(['init'], 0);
    final before = snapshot();
    final preview = (await run([...scaffold, '--dry-run'], 0))['data'] as Map;
    expect(preview['dry_run'], isTrue);
    expect(preview['files'], outputs);
    expect(snapshot(), before);

    final receipt = (await run(scaffold, 0))['data'] as Map;
    expect(receipt['dry_run'], isFalse);
    expect(receipt['files'], outputs);
    expect(receipt['sha256'], preview['sha256']);
    expect(receipt['sha256'], {
      for (final path in outputs)
        path: sha256.convert(file(path).readAsBytesSync()).toString(),
    });
    expect(snapshot(), {
      ...before,
      'lib/design': 'directory',
      'lib/l10n': 'directory',
      for (final path in outputs)
        path: base64Encode(file(path).readAsBytesSync()),
    });
    expect(
      file('test/app_tokens_test.dart').readAsStringSync(),
      contains('package:starter_demo/design/app_tokens.dart'),
    );
    expect(
      file('DEVKIT_STARTER.md').readAsStringSync(),
      contains('flutter test'),
    );
    await expectRefusal();
  });

  test('journals all five outputs only on request and after preview', () async {
    write('pubspec.yaml', manifest);
    await run(['init'], 0);
    const command = [...scaffold, '--journal'];
    final before = snapshot();
    final plan = (await run([...command, '--dry-run'], 0))['data'] as Map;
    expect(plan['transaction_id'], isNull);
    expect(snapshot(), before);

    final receipt = (await run(command, 0))['data'] as Map;
    expect(receipt['sha256'], plan['sha256']);
    final id = receipt['transaction_id'] as String;
    final journal = (await run(['transaction', 'inspect', id], 0))['data'];
    expect(journal['status'], 'complete');
    final paths = journal['paths'] as List;
    expect(paths.map((record) => record['path']), unorderedEquals(outputs));
    for (final record in paths) {
      expect(record['recorded_created'], isTrue);
      expect(record['status'], 'matches');
    }
  });

  test('validates the English source and reports the missing target', () async {
    write('pubspec.yaml', manifest);
    await run(['init'], 0);
    await run(scaffold, 0);
    final catalog =
        jsonDecode(file('lib/l10n/app_en.arb').readAsStringSync()) as Map;
    expect(catalog['@@locale'], 'en');
    const validate = ['l10n', 'validate'];
    final before = snapshot();
    final report = (await run(validate, 4))['data'] as Map;
    expect(report['source']['status'], 'passed');
    expect(report['source']['path'], 'lib/l10n/app_en.arb');
    expect(report['gaps'], [
      {'kind': 'target_catalogs_missing'},
    ]);
    expect(snapshot(), before);

    write('lib/l10n/app_fr.arb', jsonEncode({...catalog, '@@locale': 'fr'}));
    expect((await run(validate, 0))['data']['status'], 'passed');
  });

  test(
    'requires explicit selection and an initialized built-in profile',
    () async {
      write('pubspec.yaml', manifest);
      await expectRefusal();
      await run(['init', '--profile', 'custom'], 0);
      await expectRefusal();

      write('profile.yaml', 'schema_version: 1\nid: minimal\nversion: 1.0.0\n');
      await run(['profile', 'import', 'profile.yaml'], 0);
      write(
        'devkit.yaml',
        'schema_version: 1\nprofile: minimal\nprofile_version: 1.0.0\n',
      );
      await expectRefusal();

      write('devkit.yaml', 'schema_version: 1\nprofile: minimal\n');
      await expectRefusal(['profile', 'scaffold']);
      await expectRefusal(['profile', 'scaffold', 'custom']);
      await expectRefusal([...scaffold, 'extra']);
    },
  );

  test(
    'requires a package name and both SDK dependencies in the proper sections',
    () async {
      await run(['init'], 0);
      await expectRefusal();
      for (final invalid in [
        '$runtime$development',
        for (final invalidName in [
          'bad-name',
          'class',
          'flutter',
          'flutter_test',
        ])
          'name: $invalidName\n$runtime$development',
        '$name$development',
        '$name$runtime',
        '${name}dependencies: {flutter: any}\n$development',
        '$name${runtime}dev_dependencies: {flutter_test: any}\n',
        '$name$runtime$flutterTest',
        '$name$development$flutter',
      ]) {
        write('pubspec.yaml', invalid);
        await expectRefusal();
      }
    },
  );

  test('refuses existing localization packages and configuration', () async {
    await run(['init'], 0);
    for (final existing in [
      '$name$runtime  easy_localization: ^3.0.8\n$development',
      '$name$runtime  slang: any\n$development',
      '${manifest}flutter_intl: {enabled: true}\n',
    ]) {
      write('pubspec.yaml', existing);
      await expectRefusal();
    }
  });

  for (final existing in [
    'lib/design/spacing.dart',
    'lib/l10n/strings.arb',
    '.devkit/design/tokens.json',
    'lib/src/l10n/labels.dart',
    'lib/i18n/messages.dart',
    'assets/translations/en.json',
    'lib/theme/colors.dart',
    'l10n.yaml',
    'DEVKIT_STARTER.md',
    'test/app_tokens_test.dart',
  ]) {
    test('refuses existing $existing before creating any files', () async {
      write('pubspec.yaml', manifest);
      write(existing, 'Preserve this existing file.\r\n');
      await run(['init'], 0);
      await expectRefusal();
    });
  }

  test(
    'preflights a protected last destination before creating any files',
    () async {
      write('pubspec.yaml', manifest);
      await run(['init', '--protect', 'test/app_tokens_test.dart'], 0);
      await expectRefusal();
    },
  );

  test(
    'refuses a linked test directory without writing through it',
    () async {
      write('pubspec.yaml', manifest);
      await run(['init'], 0);
      final destination = Directory(p.join(root.path, 'destination'))
        ..createSync();
      Link(p.join(root.path, 'test')).createSync(destination.path);
      await expectRefusal();
    },
    skip: Platform.isWindows
        ? 'Creating symbolic links may require privileges.'
        : false,
  );
}
