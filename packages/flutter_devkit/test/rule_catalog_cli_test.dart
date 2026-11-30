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

  Map<String, String> summary(String ruleId, String label) => {
    'id': ruleId,
    'version': label,
    'severity': 'error',
    'enforcement': 'deterministic',
    'path': catalogPath(ruleId, label),
  };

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

    file('devkit.yaml').writeAsStringSync('invalid_yaml: [');
    final invalidConfig = snapshot();
    expect((await run(['rule', 'inspect', id, version], 0))['data'], {
      ...manifest,
      'path': expected,
    });
    expect((await run(['rule', 'list', '--versions'], 0))['data'], {
      'status': 'complete',
      'rules': [
        summary(id, version),
        summary(id, '1.2.3-rc.1+build'),
        summary('style-001', version),
      ],
      'skipped': {},
    });
    for (final (ruleId, label) in [
      ('Style-001', version),
      (id, '1.2.3-rc.1+BUILD'),
      (id, '^1.2.3'),
    ]) {
      await run(['rule', 'inspect', ruleId, label], 2);
    }
    expect(snapshot(), invalidConfig);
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

  test('returns empty inventory before managed rules are installed', () async {
    expect((await run(['rule', 'list', '--versions'], 0))['data'], {
      'status': 'complete',
      'rules': [],
      'skipped': {},
    });
    await run(['rule', 'inspect', id, version], 2);
    expect(snapshot(), isEmpty);
  });

  test(
    'reports bounded partial evidence around invalid stored rules',
    () async {
      await run(['init'], 0);
      file('candidate.yaml').writeAsStringSync(jsonEncode(manifest));
      await run(add, 0);
      final valid = file(catalogPath(id, version));
      final malformed = file(catalogPath('MALFORMED-001', version))
        ..writeAsStringSync('malformed_body_marker: [unfinished');
      final wrongIdentity = file(catalogPath('WRONG-001', version))
        ..writeAsBytesSync(valid.readAsBytesSync());
      Directory(file(catalogPath('DIRECTORY-001', version)).path).createSync();
      if (!Platform.isWindows) {
        Link(file(catalogPath('LINK-001', version)).path)
            .createSync(valid.path);
      }

      final before = snapshot();
      final report = await run(['rule', 'list', '--versions'], 4);
      final data = report['data'] as Map;
      expect(data['status'], 'partial');
      expect(data['rules'], [summary(id, version)]);
      expect(data['skipped'], {
        'invalid_record': 2,
        'unsafe_entry': Platform.isWindows ? 1 : 2,
      });
      for (final marker in [
        'malformed_body_marker',
        'lib/required.dart',
        p.basename(malformed.path),
        p.basename(wrongIdentity.path),
      ]) {
        expect(jsonEncode(report), isNot(contains(marker)));
      }
      await run(['rule', 'inspect', 'WRONG-001', version], 2);
      expect((await run(['rule', 'inspect', id, version], 0))['data'], {
        ...manifest,
        'path': catalogPath(id, version),
      });
      expect(snapshot(), before);
    },
  );

  test(
    'reports partial inventory when the entry budget is exhausted',
    () async {
      for (var index = 0; index < 1025; index++) {
        final key = index.toRadixString(16).padLeft(64, '0');
        Directory(file('.devkit/rule-versions/$key.yaml').path)
            .createSync(recursive: true);
      }
      final before = snapshot();
      expect((await run(['rule', 'list', '--versions'], 4))['data'], {
        'status': 'partial',
        'rules': [],
        'skipped': {'entry_limit': 1},
      });
      expect(snapshot(), before);
    },
  );

  test('stops inventory when the cumulative read budget is exceeded', () async {
    const bytes = 33 * 1024 * 1024;
    final records = [
      for (final ruleId in ['FIRST-001', 'SECOND-001'])
        file(catalogPath(ruleId, version)),
    ];
    records.first.parent.createSync(recursive: true);
    for (final record in records) {
      final handle = record.openSync(mode: FileMode.write);
      try {
        handle.truncateSync(bytes);
      } finally {
        handle.closeSync();
      }
    }
    expect((await run(['rule', 'list', '--versions'], 4))['data'], {
      'status': 'partial',
      'rules': [],
      'skipped': {'byte_limit': 1},
    });
    expect(records.map((record) => record.lengthSync()), [bytes, bytes]);
  });
}
