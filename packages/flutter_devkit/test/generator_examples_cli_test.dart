import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const config = '''
schema_version: 1
profile: minimal
generators:
  command_receipt:
    template: templates/command_receipt
    output: "{{feature_path}}/data/models"
    naming: "{{name}}_receipt.dart"
  desktop_panel:
    template: templates/desktop_panel
    output: "{{feature_path}}/presentation/widgets"
''';
  const refusalFlags = <List<String>>[
    ['--dry-run'],
    [],
    ['--journal'],
  ];
  late Directory root;
  File file(String path) => File(p.joinAll([root.path, ...path.split('/')]));
  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? digest(entry)
          : null,
  };

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-examples-');
    file('devkit.yaml').writeAsStringSync(config);
    file('templates/command_receipt')
      ..parent.createSync()
      ..writeAsStringSync('class {{class_name}}Receipt {}');
    file('templates/desktop_panel')
        .writeAsStringSync('class {{class_name}}DesktopPanel {}');
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args, [
    int expected = 0,
  ]) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: '$args\n$output');
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  test('lists, inspects and validates both examples without writing', () async {
    final before = snapshot();
    for (final group in ['make', 'generator']) {
      final result = await run([group, 'list']);
      expect(
        result['data']['types'],
        containsAll(['command_receipt', 'desktop_panel']),
      );
    }
    for (final (type, output, naming) in [
      (
        'command_receipt',
        '{{feature_path}}/data/models',
        '{{name}}_receipt.dart',
      ),
      (
        'desktop_panel',
        '{{feature_path}}/presentation/widgets',
        '{{name}}_desktop_panel.dart',
      ),
    ]) {
      for (final action in ['inspect', 'validate']) {
        final data = (await run(['generator', action, type]))['data'];
        expect(data['origin'], 'project');
        expect(data['status'], action == 'inspect' ? 'inspected' : 'valid');
        expect(data['template']['path'], 'templates/$type');
        expect(data['output'], output);
        expect(data['naming'], naming);
      }
    }
    expect(snapshot(), before);
  });

  for (final (type, name, path, source) in [
    (
      'command_receipt',
      'logout',
      'lib/features/logout/data/models/logout_receipt.dart',
      'class LogoutReceipt {}',
    ),
    (
      'desktop_panel',
      'settings',
      'lib/features/settings/presentation/widgets/settings_desktop_panel.dart',
      'class SettingsDesktopPanel {}',
    ),
  ]) {
    test(
      'make $type $name matches its preview and refuses duplicates',
      () async {
        final command = ['make', type, name];
        final before = snapshot();
        final preview = (await run([...command, '--dry-run']))['data'];
        expect(preview['dry_run'], isTrue);
        expect(preview['files'], [path]);
        expect(snapshot(), before);

        final applied = (await run(command))['data'];
        expect(applied['dry_run'], isFalse);
        expect(applied['files'], [path]);
        expect(applied['sha256'], preview['sha256']);
        expect(applied['sha256'], {path: digest(file(path))});
        expect(file(path).readAsStringSync().trim(), source);

        final after = snapshot();
        for (final flags in refusalFlags) {
          final refusal = await run([...command, ...flags], 2);
          expect(refusal['message'], contains('already exists: $path'));
          expect(snapshot(), after);
        }
      },
    );
  }

  for (final (value, validationCode) in [
    ('null', 2),
    ('42', 2),
    ('""', 3),
    ('"{{name}}.txt"', 3),
    ('"../{{name}}.dart"', 3),
  ]) {
    test('explicit naming $value cannot fall back or write files', () async {
      file('devkit.yaml').writeAsStringSync('$config    naming: $value\n');
      final before = snapshot();
      final validation = await run([
        'generator',
        'validate',
        'desktop_panel',
      ], validationCode);
      if (validationCode == 3) {
        expect(validation['data']['invalid_path_patterns'], ['naming']);
      } else {
        expect(validation['message'], contains('naming'));
      }
      expect(snapshot(), before);
      for (final flags in refusalFlags) {
        await run(['make', 'desktop_panel', 'settings', ...flags], 2);
        expect(snapshot(), before);
      }
    });
  }
}
