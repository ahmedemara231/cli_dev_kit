import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-rule-catalog-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File file(String path) => File(p.joinAll([root.path, ...path.split('/')]));

  Map<String, String?> snapshot() => {
    for (final item in root.listSync(recursive: true, followLinks: false))
      p.relative(item.path, from: root.path): item is File
          ? base64Encode(item.readAsBytesSync())
          : null,
  };

  Future<Map<String, dynamic>> run(List<String> command, int expected) async {
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final exit = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...command,
    ]);
    final result = jsonDecode(stdout.toString()) as Map<String, dynamic>;
    expect(stderr.toString(), isEmpty);
    expect(exit, expected, reason: result.toString());
    expect(result['exit_code'], expected);
    return result;
  }

  const id = 'STYLE-001';
  const version = '1.2.3-rc.1+Build';
  const rule = <String, Object?>{
    'id': id,
    'severity': 'error',
    'enforcement': 'deterministic',
    'validator': 'required_paths',
    'config': {
      'paths': ['lib/required.dart'],
    },
  };
  const manifest = {'schema_version': 1, 'version': version, 'rule': rule};
  const add = ['rule', 'add', 'candidate.yaml'];

  String catalogPath(String ruleId, String label) =>
      '.devkit/rule-versions/${sha256.convert(utf8.encode(jsonEncode([ruleId, label])))}.yaml';

  test('persists exact versions without changing the effective rule', () async {
    file('devkit.yaml').writeAsStringSync('''
schema_version: 1
profile: minimal
rules:
  - id: $id
    severity: warning
    enforcement: manual
    description: Active project review.
''');
    final active = (await run(['rule', 'inspect', id], 0))['data'];
    final source = file('candidate.yaml')
      ..writeAsStringSync(jsonEncode(manifest));
    final before = snapshot();
    final preview = (await run([...add, '--dry-run'], 0))['data'] as Map;
    final expected = catalogPath(id, version);
    expect(preview['dry_run'], isTrue);
    expect(preview['files'], [expected]);
    expect(snapshot(), before);

    final receipt = (await run(add, 0))['data'] as Map;
    final installed = file(expected);
    final installedBytes = installed.readAsBytesSync();
    expect(receipt['dry_run'], isFalse);
    expect(receipt['files'], preview['files']);
    expect(receipt['sha256'], preview['sha256']);
    expect(receipt['sha256'], {
      expected: sha256.convert(installedBytes).toString(),
    });
    expect(loadYaml(utf8.decode(installedBytes)), manifest);
    expect(source.readAsStringSync(), jsonEncode(manifest));

    final after = snapshot();
    await run(add, 2);
    expect(snapshot(), after);

    for (final (ruleId, label) in [
      (id, '1.2.3-rc.1+build'),
      ('style-001', version),
    ]) {
      final candidate = {
        ...manifest,
        'version': label,
        'rule': {...rule, 'id': ruleId},
      };
      source.writeAsStringSync(jsonEncode(candidate));
      final data = (await run(add, 0))['data'] as Map;
      final other = catalogPath(ruleId, label);
      expect(data['files'], [other]);
      expect(loadYaml(file(other).readAsStringSync()), candidate);
    }
    expect(installed.readAsBytesSync(), installedBytes);
    expect((await run(['rule', 'inspect', id], 0))['data'], active);
    expect((await run(['rule', 'list'], 0))['data'], {
      'rules': [(active as Map)['rule']],
    });
    expect(
      snapshot()[p.normalize('devkit.yaml')],
      before[p.normalize('devkit.yaml')],
    );
  });

  test(
    'rejects malformed, unsafe, or sensitive definitions before creating files',
    () async {
      await run(['init'], 0);
      final candidate = file('candidate.yaml');
      final sensitiveFixture = 'ghp_${'a' * 36}';
      for (final content in [
        'schema_version: [unfinished',
        jsonEncode({...manifest, 'schema_version': 2}),
        jsonEncode({...manifest, 'version': 1}),
        jsonEncode({...manifest, 'version': '^1.2.3'}),
        jsonEncode({...manifest, 'source': 'unsupported'}),
        jsonEncode({
          ...manifest,
          'rule': [rule],
        }),
        jsonEncode({
          ...manifest,
          'rule': {...rule, 'instructions': 'unsupported'},
        }),
        jsonEncode({
          ...manifest,
          'rule': {...rule, 'description': sensitiveFixture},
        }),
        jsonEncode({
          ...manifest,
          'rule': {
            ...rule,
            'config': {
              'paths': ['../outside.dart'],
            },
          },
        }),
      ]) {
        candidate.writeAsStringSync(content);
        final before = snapshot();
        final failure = await run(add, 2);
        expect(jsonEncode(failure), isNot(contains(sensitiveFixture)));
        expect(snapshot(), before);
      }
      candidate.writeAsStringSync(jsonEncode(manifest));
      final before = snapshot();
      await run(['rule', 'add', '../candidate.yaml'], 2);
      expect(snapshot(), before);
    },
  );

  test('honors catalog path protection on preview and apply', () async {
    await run(['init', '--protect', '.devkit/rule-versions'], 0);
    file('candidate.yaml').writeAsStringSync(jsonEncode(manifest));
    final before = snapshot();
    await run([...add, '--dry-run'], 2);
    await run(add, 2);
    expect(snapshot(), before);
  });
}
