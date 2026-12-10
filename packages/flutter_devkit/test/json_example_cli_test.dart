import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const path = 'selected example.json';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-example-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', ...args]);
    expect(errors.toString(), isEmpty);
    expect(exit, expected, reason: output.toString());
    return jsonDecode(output.toString()) as Map;
  }

  Future<Map> inspect(
    String source,
    int expected, {
    bool example = true,
  }) async {
    final file = File(p.join(root.path, path))..writeAsStringSync(source);
    final bytes = file.readAsBytesSync();
    final report = await run([
      'api',
      'inspect',
      path,
      if (example) '--example',
    ], expected);
    expect(file.readAsBytesSync(), bytes);
    expect(root.listSync().map((entry) => entry.path), [file.path]);
    if (expected == 0) {
      expect(report['data']['source'], {
        'format': 'json_example',
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    return report;
  }

  test(
    'records type, property presence and observed null independently',
    () async {
      final report = await inspect(
        jsonEncode([
          {
            'name': 'withheld_value',
            'count': 4,
            'private_email@example.invalid': true,
          },
          {'name': null},
          {'count': 2.0},
          null,
        ]),
        0,
      );
      final data = report['data'] as Map;
      expect(data['authority'], 'example_observation');
      expect(data['schema_compatibility'], 'unverified');
      expect(data['structure'], {
        'type_counts': {'array': 1},
        'items': {
          'type_counts': {'null': 1, 'object': 3},
          'properties': {
            'count': {
              'present_count': 2,
              'type_counts': {'number': 2},
            },
            'name': {
              'present_count': 2,
              'type_counts': {'null': 1, 'string': 1},
            },
          },
          'withheld_property_count': 1,
        },
      });
      expect(jsonEncode(report), isNot(contains('withheld_value')));
      expect(jsonEncode(report), isNot(contains('private_email')));
    },
  );

  test(
    'requires explicit example selection and retains empty observations',
    () async {
      await inspect('{"a":0}', 2, example: false);
      final empty = await inspect('{"items":[],"value":{}}', 0);
      expect(empty['data']['structure'], {
        'type_counts': {'object': 1},
        'properties': {
          'items': {
            'present_count': 1,
            'type_counts': {'array': 1},
            'items': null,
          },
          'value': {
            'present_count': 1,
            'type_counts': {'object': 1},
            'properties': {},
          },
        },
      });
      final single = await inspect('null', 0);
      expect(single['data']['structure'], {
        'type_counts': {'null': 1},
      });
    },
  );

  test('refuses malformed, ambiguous and oversized observations', () async {
    final sources = [
      '{"secret_marker":',
      '{"secret_marker":1,"secret_marker":2}',
      '1e999999',
      '${'[' * 34}null${']' * 34}',
      jsonEncode(List.filled(10001, 0)),
      jsonEncode({for (var i = 0; i < 129; i++) 'property$i': true}),
    ];
    for (final source in sources) {
      final rejected = await inspect(source, 2);
      expect(jsonEncode(rejected), isNot(contains('secret_marker')));
    }
  });

  test(
    'imports only example observations with protected create-only replay',
    () async {
      const source =
          '[{"items":[1],"label":"withheld_example_value"},{"label":null}]';
      final original = (await inspect(source, 0))['data'] as Map;
      await run(['init', '--protect', '.devkit/contracts/protected.json'], 0);
      await run(['api', 'import', path, '--example', '--name', 'protected'], 2);
      const command = [
        'api',
        'import',
        path,
        '--example',
        '--name',
        'observations',
      ];
      final receipt = (await run([...command, '--dry-run'], 0))['data'] as Map;
      final stored = File(
        p.join(root.path, '.devkit', 'contracts', 'observations.json'),
      );
      expect(stored.existsSync(), isFalse);
      final result = (await run(command, 0))['data'] as Map;
      expect(result['sha256'], receipt['sha256']);
      expect(result['structure'], original['structure']);
      expect(
        stored.readAsStringSync(),
        isNot(contains('withheld_example_value')),
      );
      expect((await run(['api', 'list'], 0))['data']['contracts'], [
        'observations',
      ]);
      await run(command, 2);
      final file = File(p.join(root.path, path));
      expect(file.readAsStringSync(), source);
      file.deleteSync();
      final replay = await run([
        'api',
        'inspect',
        'observations',
        '--stored',
      ], 0);
      expect(replay['data'], {'contract': 'observations', ...original});
      await run(['api', 'operations', 'observations'], 2);
      await run(['api', 'model', 'observations', 'Item', 'model'], 2);
      await run(['api', 'inspect', 'observations', '--stored', '--example'], 2);

      final corrupted = jsonDecode(stored.readAsStringSync()) as Map;
      corrupted['structure']['items']['properties']['label']['present_count'] =
          3;
      stored.writeAsStringSync(jsonEncode(corrupted));
      final refused = await run([
        'api',
        'inspect',
        'observations',
        '--stored',
      ], 2);
      expect(refused['data'], isEmpty);
    },
  );
}
