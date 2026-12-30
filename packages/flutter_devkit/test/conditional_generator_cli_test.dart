import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const project = 'schema_version: 1\nprofile: minimal\n';
  const definition = '''
generators:
  badge:
    output: lib/badges
    naming: '{{name}}.dart'
    content: "const privateMarker = '{{mode}}: {{label}}';"
    variables: {label: 'inactive fallback', mode: plain}
    required_when: {label: {input: mode, equals: detailed}}
''';
  const draft = 'badge.yaml';
  const portable = 'schema_version: 1\n$definition';
  const importCommand = ['generator', 'import', draft];
  const selected = ['--var', 'mode=detailed'];
  final secret = 'ghp_${'a' * 36}';
  late Directory root;
  late File config;

  File file(String relative) =>
      File(p.joinAll([root.path, ...relative.split('/')]));
  String digest(File file) => sha256.convert(file.readAsBytesSync()).toString();
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? digest(entry)
          : null,
  };

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-conditional-');
    config = file('devkit.yaml')..writeAsStringSync('$project$definition');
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
    for (final value in [
      'privateMarker',
      'inactive fallback',
      'plain',
      'detailed',
      'privateLabel',
      secret,
    ]) {
      expect(output.toString(), isNot(contains(value)));
    }
    expect(code, expected, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  test(
    'inspects and validates the condition without exposing values',
    () async {
      final before = snapshot();
      for (final action in ['inspect', 'validate']) {
        final result = await run(['generator', action, 'badge']);
        expect(result['data']['inputs'], [
          {
            'name': 'label',
            'source': 'conditional',
            'required_when_input': 'mode',
          },
          {'name': 'mode', 'source': 'default'},
        ]);
        expect(snapshot(), before);
      }
    },
  );

  test('requires review and refuses credentials in the comparison', () async {
    config.writeAsStringSync(project);
    final source = file(draft)..writeAsStringSync(portable);
    final before = snapshot();
    await run(importCommand, 7);
    await run([...importCommand, '--dry-run']);
    expect(snapshot(), before);

    source.writeAsStringSync(portable.replaceFirst('detailed', secret));
    final changed = snapshot();
    await run([...importCommand, '--dry-run'], 2);
    expect(snapshot(), changed);
  });

  test(
    'reviewed import preserves both render paths and preview digests',
    () async {
      config.writeAsStringSync(project);
      final source = file(draft)..writeAsStringSync(portable);
      final review =
          (await run([...importCommand, '--dry-run']))['data'] as Map;
      final approval = [
        ...importCommand,
        for (final key in ['baseline', 'candidate', 'generator']) ...[
          '--expect-$key',
          review['${key}_sha256'] as String,
        ],
      ];
      source.writeAsStringSync(portable.replaceFirst('detailed', 'other'));
      final changed = snapshot();
      await run(approval, 2);
      expect(snapshot(), changed);
      source.writeAsStringSync(portable);
      await run(approval);
      expect(digest(config), review['candidate_sha256']);
      source.deleteSync();

      Future<void> render(String name, List<String> args, String value) async {
        final path = 'lib/badges/$name.dart';
        final command = ['make', 'badge', name, ...args];
        final before = snapshot();
        final preview = (await run([...command, '--dry-run']))['data'];
        expect(preview['dry_run'], isTrue);
        expect(preview['files'], [path]);
        expect(snapshot(), before);
        final applied = (await run(command))['data'];
        expect(applied['sha256'], preview['sha256']);
        expect(applied['sha256'], {path: digest(file(path))});
        expect(
          file(path).readAsStringSync().trim(),
          "const privateMarker = '$value';",
        );
      }

      await render('book', [], 'plain: inactive fallback');
      await render('author', [
        ...selected,
        '--var',
        'label=privateLabel',
      ], 'detailed: privateLabel');
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'refuses missing, blank and inactive overrides without writes',
    () async {
      final before = snapshot();
      for (final args in [
        selected,
        [...selected, '--var', 'label='],
        [...selected, '--var', 'label=   '],
        ['--var', 'label=privateLabel'],
        ['--var', 'label='],
      ]) {
        for (final dryRun in [true, false]) {
          final refusal = await run([
            'make',
            'badge',
            'book',
            ...args,
            if (dryRun) '--dry-run',
          ], 2);
          expect(refusal['message'], contains('label'));
          expect(snapshot(), before);
        }
      }
    },
  );

  test('rejects a core role binding on a conditional target', () async {
    const bindings = '''
generator_role_bindings:
  badge:
    label: {role: model, select: symbol}
''';
    config.writeAsStringSync('$project$bindings');
    file(draft).writeAsStringSync(portable);
    final original = snapshot();
    await run([...importCommand, '--dry-run'], 2);
    expect(snapshot(), original);

    config.writeAsStringSync('$project$definition$bindings');
    final before = snapshot();
    for (final command in [
      ['generator', 'inspect', 'badge'],
      ['generator', 'validate', 'badge'],
      ['make', 'badge', 'book'],
    ]) {
      final refusal = await run(command, 2);
      expect(refusal['message'], contains('conditional'));
      expect(snapshot(), before);
    }
  });
}
