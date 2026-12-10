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

  Map<String, Object?> selectedRule(
    Map<String, Object?> definition,
    String label,
  ) => {
    ...definition,
    'version': label,
    'path': catalogPath(definition['id'] as String, label),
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

  test(
    'selects exact stored rules in effective checks and ADR evidence',
    () async {
      await run(['init'], 0);
      file('profile.yaml').writeAsStringSync('''
schema_version: 1
id: review
version: 1.0.0
rules:
  - id: $id
    severity: warning
    enforcement: manual
    description: Profile review.
  - id: PROFILE-DEFAULT
    severity: info
    enforcement: semantic
''');
      await run(['profile', 'import', 'profile.yaml'], 0);
      final config = file('devkit.yaml');
      const inlineId = 'PROJECT-INLINE';
      const inline = {
        'id': inlineId,
        'severity': 'info',
        'enforcement': 'manual',
      };
      const settings = {
        'schema_version': 1,
        'profile': 'review',
        'profile_version': '1.0.0',
        'rules': [inline],
      };
      config.writeAsStringSync(jsonEncode(settings));
      final candidate = file('candidate.yaml')
        ..writeAsStringSync(jsonEncode(manifest));
      await run(add, 0);
      const pinOnlyId = 'PIN-ONLY';
      const pinOnly = {
        'id': pinOnlyId,
        'severity': 'info',
        'enforcement': 'manual',
      };
      candidate.writeAsStringSync(jsonEncode({...manifest, 'rule': pinOnly}));
      await run(add, 0);
      const alternateVersion = '2.0.0';
      final alternate = <String, Object?>{
        ...rule,
        'config': {
          'paths': ['lib/alternate.dart'],
        },
      };
      candidate.writeAsStringSync(
        jsonEncode({
          ...manifest,
          'version': alternateVersion,
          'rule': alternate,
        }),
      );
      await run(add, 0);
      final managedInventory = (await run([
        'rule',
        'list',
        '--versions',
      ], 0))['data'];

      final inherited = (await run(['rule', 'inspect', id], 0))['data'] as Map;
      expect(inherited['rule'], containsPair('description', 'Profile review.'));
      expect(
        (inherited['rule'] as Map).keys,
        isNot(contains(anyOf('version', 'path'))),
      );
      expect((await run(['rule', 'inspect', inlineId], 0))['data'], {
        'rule': inline,
      });
      await run(['rule', 'inspect', pinOnlyId], 2);
      file('decision.json').writeAsStringSync(
        jsonEncode({
          'schema_version': 1,
          'id': 'ADR-001',
          'title': 'Review selected rules',
          'date': '2026-11-30',
          'status': 'accepted',
          'context': 'A generated file needs review.',
          'decision': 'Review the active rules.',
          'rationale': 'The project selects relevant rules explicitly.',
          'alternatives': ['Review all local manifests.'],
          'links': {
            'rules': [id, pinOnlyId, inlineId],
          },
        }),
      );
      await run(['decision', 'add', 'decision.json'], 0);
      const verify = ['decision', 'inspect', 'ADR-001', '--verify-links'];
      Map<String, Map> links(Map<String, dynamic> response) {
        final decision = (response['data'] as Map)['decision'] as Map;
        final verification = decision['link_verification'] as Map;
        return {
          for (final link in (verification['references'] as List).cast<Map>())
            link['reference'] as String: link,
        };
      }

      Map<String, String> link(String ruleId, String status, {String? label}) =>
          {
            'kind': 'rules',
            'reference': ruleId,
            'status': status,
            'source': 'effective_rule_catalog',
            if (label != null) ...{
              'version': label,
              'path': catalogPath(ruleId, label),
            },
          };

      expect(links(await run(verify, 4)), {
        id: link(id, 'resolved'),
        pinOnlyId: link(pinOnlyId, 'missing'),
        inlineId: link(inlineId, 'resolved'),
      });

      config.writeAsStringSync(jsonEncode({...settings, 'rule_versions': {}}));
      expect((await run(['rule', 'inspect', id], 0))['data'], inherited);
      config.writeAsStringSync(
        jsonEncode({
          ...settings,
          'rule_versions': {id: version, pinOnlyId: version},
        }),
      );
      final pinned = snapshot();
      final exact =
          (await run(['rule', 'inspect', id, version], 0))['data'] as Map;
      final chosen = selectedRule(rule, version);
      expect(chosen, {
        ...(exact['rule'] as Map),
        'version': exact['version'],
        'path': exact['path'],
      });
      expect((await run(['rule', 'inspect', id], 0))['data'], {'rule': chosen});
      final effective = (await run(['rule', 'list'], 0))['data'] as Map;
      expect(
        (effective['rules'] as List),
        unorderedEquals([
          chosen,
          selectedRule(pinOnly, version),
          inline,
          {
            'id': 'PROFILE-DEFAULT',
            'severity': 'info',
            'enforcement': 'semantic',
          },
        ]),
      );
      final explained = (await run(['rule', 'explain', id], 3))['data'] as Map;
      expect(explained['evaluation'], 'failed');
      expect(explained['rule'], chosen);
      expect(
        (explained['findings'] as List).single,
        containsPair('path', 'lib/required.dart'),
      );
      final failed = (await run(['rule', 'validate'], 3))['data'] as Map;
      expect(failed['findings'], contains(containsPair('id', id)));
      expect(links(await run(verify, 0)), {
        id: link(id, 'resolved', label: version),
        pinOnlyId: link(pinOnlyId, 'resolved', label: version),
        inlineId: link(inlineId, 'resolved'),
      });
      expect(
        (await run(['rule', 'list', '--versions'], 0))['data'],
        managedInventory,
      );
      expect(snapshot(), pinned);

      final evidence = file('lib/required.dart');
      evidence.parent.createSync();
      evidence.writeAsStringSync('class Required {}\n');
      final withEvidence = snapshot();
      await run(['rule', 'validate'], 0);
      expect(snapshot(), withEvidence);

      config.writeAsStringSync(
        jsonEncode({
          ...settings,
          'rule_versions': {id: alternateVersion, pinOnlyId: version},
        }),
      );
      final changedPin = snapshot();
      final newDefinition = selectedRule(alternate, alternateVersion);
      expect((await run(['rule', 'inspect', id], 0))['data'], {
        'rule': newDefinition,
      });
      final changed = (await run(['rule', 'explain', id], 3))['data'] as Map;
      expect(changed['rule'], newDefinition);
      expect(
        (changed['findings'] as List).single,
        containsPair('path', 'lib/alternate.dart'),
      );
      expect(
        links(await run(verify, 0))[id],
        link(id, 'resolved', label: alternateVersion),
      );
      expect(snapshot(), changedPin);

      config.writeAsStringSync(
        jsonEncode({
          ...settings,
          'rule_versions': {id: '3.0.0'},
        }),
      );
      final missingPin = snapshot();
      await run(['rule', 'inspect', id], 2);
      expect(links(await run(verify, 4))[id], link(id, 'unavailable_catalog'));
      expect(snapshot(), missingPin);
    },
  );

  test(
    'repairs a missing pin and rejects invalid pins and inline conflicts',
    () async {
      await run(['init'], 0);
      file('candidate.yaml').writeAsStringSync(jsonEncode(manifest));
      final config = file('devkit.yaml');
      const settings = {'schema_version': 1, 'profile': 'minimal'};
      final selected = jsonEncode({
        ...settings,
        'rule_versions': {id: version},
      });
      config.writeAsStringSync(selected);
      await run(['rule', 'inspect', id], 2);
      await run(add, 0);
      expect(config.readAsStringSync(), selected);
      expect((await run(['rule', 'inspect', id], 0))['data'], {
        'rule': selectedRule(rule, version),
      });
      final inventory = (await run(['rule', 'list', '--versions'], 0))['data'];
      for (final choice in <Map<String, Object?>>[
        {'rule_versions': null},
        {
          'rule_versions': [id, version],
        },
        {
          'rule_versions': {id: 1},
        },
        {
          'rule_versions': {id: '^1.2.3'},
        },
        {
          'rule_versions': {id: '1.2.3-rc.1+BUILD'},
        },
        {
          'rule_versions': {'style-001': version},
        },
        {
          'rule_versions': {'INVALID/ID': version},
        },
        {
          'rule_versions': {'MISSING-001': version},
        },
        {
          'rule_versions': {id: version},
          'rules': [rule],
        },
      ]) {
        config.writeAsStringSync(jsonEncode({...settings, ...choice}));
        final before = snapshot();
        await run(['rule', 'list'], 2);
        expect(
          (await run(['rule', 'list', '--versions'], 0))['data'],
          inventory,
        );
        expect(snapshot(), before);
      }

      config.writeAsStringSync(selected);
      file(catalogPath(id, version)).writeAsStringSync('malformed_marker: [');
      final before = snapshot();
      final failure = await run(['rule', 'inspect', id], 2);
      expect(jsonEncode(failure), isNot(contains('malformed_marker')));
      await run(['rule', 'list', '--versions'], 4);
      expect(snapshot(), before);
    },
  );
}
