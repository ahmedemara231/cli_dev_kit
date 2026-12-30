import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:flutter_devkit/src/config_edit_writer.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const project = 'schema_version: 1\nprofile: minimal\n';
  const body =
      '{{#enabled}}const privateMarker = \'on: {{value}}\';{{/enabled}}'
      '{{^enabled}}const privateMarker = \'off: {{value}}\';{{/enabled}}\n';
  const literal = 'privateValue & <{{name}}>';
  const create = [
    'generator',
    'create',
    'badge',
    'draft.json',
    '--template',
    'badge.txt',
    '--output',
    'lib',
    '--naming',
    '{{name}}.dart',
    '--input',
    'enabled',
    '--input',
    'value',
    '--template-version',
    '1.0.0',
  ];
  const register = ['generator', 'import', 'draft.json'];
  late Directory root;
  late File config;
  late File source;
  late File draft;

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
    root = Directory.systemTemp.createTempSync('devkit-mason-');
    config = file('devkit.yaml')..writeAsStringSync(project);
    source = file('badge.txt')..writeAsStringSync(body);
    draft = file('draft.json');
  });
  tearDown(() => root.deleteSync(recursive: true));

  void configure({String? engine = 'mason', bool pin = false}) {
    config.writeAsStringSync('''${project}generators:
  badge:
    output: lib
    naming: '{{name}}.dart'
    template: badge.txt
    variables: {enabled: 'true', value: '$literal'}
    ${engine == null ? '' : 'template_engine: $engine'}
    ${pin ? "template_version: '1.0.0'\n    template_sha256: '${digest(source)}'" : ''}
''');
  }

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
    final text = output.toString();
    for (final marker in ['privateMarker', 'privateValue', '{{#enabled}}']) {
      expect(text, isNot(contains(marker)));
    }
    expect(code, expected, reason: '$args\n$text');
    final report = jsonDecode(text) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  Future<void> checkMetadata(String kind, String pin) async {
    final before = snapshot();
    for (final group in ['template', 'generator']) {
      for (final action in ['inspect', 'validate']) {
        final report = await run([group, action, 'badge']);
        final template = report['data']['template'] as Map;
        expect(template['source'], kind);
        expect(template['template_engine'], 'mason');
        expect(template['template_version'], '1.0.0');
        expect(template['template_sha256'], pin);
        if (action == 'validate') {
          expect(template['validation']['status'], 'valid');
          expect(template['validation']['issues'], isEmpty);
        }
        expect(snapshot(), before);
      }
    }
  }

  Future<void> render(String name, String prefix, List<String> args) async {
    final command = ['make', 'badge', name, ...args];
    final path = 'lib/$name.dart';
    final before = snapshot();
    final preview = (await run([...command, '--dry-run']))['data'];
    expect(preview['files'], [path]);
    expect(snapshot(), before);
    final applied = (await run(command))['data'];
    expect(applied['sha256'], preview['sha256']);
    expect(applied['sha256'], {path: digest(file(path))});
    expect(
      file(path).readAsStringSync().trim(),
      "const privateMarker = '$prefix: $literal';",
    );
  }

  Future<void> refuseMake([List<String> args = const []]) async {
    final before = snapshot();
    for (final dryRun in [true, false]) {
      await run([
        'make',
        'badge',
        'sample',
        '--journal',
        ...args,
        if (dryRun) '--dry-run',
      ], 2);
      expect(snapshot(), before);
    }
  }

  test(
    'reviewed portable Mason generator preserves its pin and both branches',
    () async {
      const command = [...create, '--template-engine', 'mason'];
      final before = snapshot();
      final plan = await run([...command, '--dry-run']);
      expect(snapshot(), before);
      await run(command);
      expect(plan['data']['sha256'], {'draft.json': digest(draft)});
      final badge = jsonDecode(draft.readAsStringSync())['generators']['badge'];
      final pin = digest(source);
      expect(badge['content'], body);
      expect(badge['template_engine'], 'mason');
      expect(badge['template_sha256'], pin);
      expect(badge['variables'], {'enabled': null, 'value': null});
      source.deleteSync();

      final captured = snapshot();
      final review = (await run([...register, '--dry-run']))['data'];
      expect(snapshot(), captured);
      await run([
        ...register,
        for (final key in ['baseline', 'candidate', 'generator']) ...[
          '--expect-$key',
          review['${key}_sha256'] as String,
        ],
      ]);
      expect(digest(config), review['candidate_sha256']);
      draft.deleteSync();
      await checkMetadata('inline', pin);
      const value = ['--var', 'value=$literal'];
      await refuseMake(value);
      await render('book', 'on', [...value, '--var', 'enabled=true']);
      await render('page', 'off', [...value, '--var', 'enabled=false']);
    },
    skip: !ConfigEditWriter.isSupported,
  );

  test(
    'file template uses exact selectors and rejects changed bytes',
    () async {
      configure(pin: true);
      await checkMetadata('file', digest(source));
      for (final invalid in ['True', 'false ', '1', '']) {
        await refuseMake(['--var', 'enabled=$invalid']);
      }
      await render('book', 'on', []);
      await render('page', 'off', ['--var', 'enabled=false']);
      source.writeAsStringSync(body.replaceFirst('off', 'alt'));
      final before = snapshot();
      final report = await run(['template', 'validate', 'badge'], 3);
      final issues = report['data']['template']['validation']['issues'] as List;
      expect(issues.single, containsPair('kind', 'template_digest_mismatch'));
      expect(snapshot(), before);
      await refuseMake();
    },
  );

  test('requires explicit opt-in and rejects unknown engines', () async {
    final before = snapshot();
    await run(create, 2);
    await run([...create, '--template-engine', 'unknown'], 2);
    expect(snapshot(), before);

    for (final engine in [null, 'unknown']) {
      configure(engine: engine);
      final configured = snapshot();
      for (final group in ['template', 'generator']) {
        await run([group, 'validate', 'badge'], engine == null ? 3 : 2);
        expect(snapshot(), configured);
      }
      await refuseMake();
    }
  });

  for (final (description, section) in [
    ('mismatched close', '{{#enabled}}text{{/value}}'),
    ('undeclared selector', '{{#missing}}text{{/missing}}'),
    ('built-in selector', '{{#name}}text{{/name}}'),
    ('inactive unknown input', '{{^enabled}}{{missing}}{{/enabled}}'),
    ('inactive partial', '{{^enabled}}{{>privateMarker}}{{/enabled}}'),
  ]) {
    test('rejects $description before rendering or journaling', () async {
      source.writeAsStringSync("const privateMarker = 'ok';\n$section");
      configure();
      final before = snapshot();
      for (final group in ['template', 'generator']) {
        final report = await run([group, 'validate', 'badge'], 3);
        final validation = report['data']['template']['validation'];
        expect(validation['status'], 'invalid');
        expect(validation['issues'], isNotEmpty);
        expect(snapshot(), before);
      }
      await refuseMake();
    });
  }
}
