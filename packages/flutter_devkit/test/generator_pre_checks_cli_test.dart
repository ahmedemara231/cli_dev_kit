import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const project = 'schema_version: 1\nprofile: minimal\n';
  const make = ['make', 'model', 'book'];
  const pathRule = {
    'id': 'PATH-001',
    'severity': 'warning',
    'enforcement': 'deterministic',
    'description': 'private rule description',
    'validator': 'required_paths',
    'config': {
      'paths': ['lib/private_gate.dart'],
    },
  };
  const rules = [
    pathRule,
    {'id': 'REVIEW', 'severity': 'error', 'enforcement': 'manual'},
    {'id': 'DESIGN', 'severity': 'warning', 'enforcement': 'semantic'},
  ];
  late Directory root;
  File file(String name) => File(p.join(root.path, name));
  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  String generator(String checks, {String type = 'model'}) =>
      '''
generators:
  $type:
    output: lib
    naming: '{{name}}.dart'
    content: 'class {{class_name}}Custom {}'
    pre_checks: [$checks]
''';

  void configure(String checks) {
    // An unrelated invalid rule must not block checks of other exact IDs.
    final configuredRules = [
      ...rules,
      {...pathRule, 'id': 'BROKEN', 'validator': 'private_validator'},
    ];
    file('devkit.yaml').writeAsStringSync(
      '${project}rules: ${jsonEncode(configuredRules)}\n${generator(checks)}',
    );
  }

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-checks-'));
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
    final text = output.toString();
    for (final marker in [
      'private rule description',
      'private_gate.dart',
      'PrivateSource',
      'private_validator',
      'class {{class_name}}Custom',
      '"findings"',
      'No regular file or directory matches',
      'Requires manual evidence',
      'Requires semantic evidence',
    ]) {
      expect(text, isNot(contains(marker)), reason: args.toString());
    }
    final report = jsonDecode(text) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  Future<void> checkMetadata(
    Map<String, String> references,
    Map<String, String> results,
    int validationExit,
  ) async {
    final before = snapshot();
    final resolved = references.values.every((value) => value == 'resolved');
    for (final group in ['generator', 'make']) {
      final list = await run([group, 'list']);
      expect(
        list['data']['types'],
        resolved ? contains('model') : isNot(contains('model')),
      );
    }
    final inspect = await run([
      'generator',
      'inspect',
      'model',
    ], resolved ? 0 : 4);
    expect(inspect['data']['pre_checks'], references);
    expect(inspect['data'], isNot(contains('pre_check_results')));
    final validate = await run([
      'generator',
      'validate',
      'model',
    ], validationExit);
    expect(validate['data']['pre_checks'], references);
    expect(validate['data']['pre_check_results'], results);
    expect(snapshot(), before);
  }

  Future<void> expectRefusal() async {
    final before = snapshot();
    await run([...make, '--dry-run'], 2);
    expect(snapshot(), before);
    await run(make, 2);
    expect(snapshot(), before);
  }

  test('import preview resolves exact IDs without evaluating rules', () async {
    file('devkit.yaml')
        .writeAsStringSync('${project}rules: ${jsonEncode(rules)}\n');
    file('draft.yaml').writeAsStringSync(
      'schema_version: 1\n${generator('REVIEW, PATH-001, path-001', type: 'badge')}',
    );
    final before = snapshot();
    final review = await run([
      'generator',
      'import',
      'draft.yaml',
      '--dry-run',
    ]);
    expect(review['data']['pre_checks'], {
      'PATH-001': 'resolved',
      'REVIEW': 'resolved',
      'path-001': 'missing',
    });
    expect(review['data'], isNot(contains('pre_check_results')));
    expect(snapshot(), before);
  });

  for (final (id, reference, result, exit) in [
    ('path-001', 'missing', 'missing', 4),
    ('BROKEN', 'invalid_record', 'invalid_record', 3),
    ('REVIEW', 'resolved', 'pending', 4),
    ('DESIGN', 'resolved', 'pending', 4),
  ]) {
    test('blocks both make modes for $id ($result) without fallback', () async {
      configure(id);
      await checkMetadata({id: reference}, {id: result}, exit);
      await expectRefusal();
    });
  }

  test(
    'reports all checks and prioritizes failures over pending evidence',
    () async {
      configure('REVIEW, PATH-001, MISSING');
      await checkMetadata(
        {'REVIEW': 'resolved', 'PATH-001': 'resolved', 'MISSING': 'missing'},
        {'REVIEW': 'pending', 'PATH-001': 'failed', 'MISSING': 'missing'},
        3,
      );
      await expectRefusal();
    },
  );

  test('rechecks the required path after validation and dry run', () async {
    configure('PATH-001');
    const references = {'PATH-001': 'resolved'};
    await checkMetadata(references, {'PATH-001': 'failed'}, 3);
    await expectRefusal();

    final gate = file(p.join('lib', 'private_gate.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('class PrivateSource {}');
    await checkMetadata(references, {'PATH-001': 'passed'}, 0);
    final before = snapshot();
    await run([...make, '--dry-run']);
    expect(snapshot(), before);
    gate.deleteSync();
    await expectRefusal();

    gate.createSync();
    await run(make);
    expect(
      file(p.join('lib', 'book.dart')).readAsStringSync().trim(),
      'class BookCustom {}',
    );
  });

  test('uses a managed rule only when its version is selected', () async {
    final config = file('devkit.yaml')..writeAsStringSync(project);
    file('rule.yaml').writeAsStringSync(
      jsonEncode({'schema_version': 1, 'version': '1.0.0', 'rule': pathRule}),
    );
    await run(['rule', 'add', 'rule.yaml']);
    final definition = generator('PATH-001');
    config.writeAsStringSync('$project$definition');
    await checkMetadata({'PATH-001': 'missing'}, {'PATH-001': 'missing'}, 4);
    config.writeAsStringSync(
      '${project}rule_versions: {PATH-001: 1.0.0}\n$definition',
    );
    await checkMetadata({'PATH-001': 'resolved'}, {'PATH-001': 'failed'}, 3);
    await expectRefusal();
  });
}
