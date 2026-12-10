import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('devkit-mock-cli-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      'mock',
      ...args,
    ]);
    final result = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(code, expected, reason: result.toString());
    expect(errors.toString(), isEmpty);
    return result;
  }

  test('generates deterministic local success and empty fixtures', () async {
    File(p.join(root.path, 'schema.yaml')).writeAsStringSync('''
type: array
items:
  type: object
  required: [label, quantity]
  properties:
    label:
      type: string
      maxLength: 16
      example: fixture_input_value
    quantity:
      type: integer
      minimum: 1
      maximum: 8
''');
    const args = ['generate', 'schema.yaml', '--seed', '17'];
    final first = (await run(args, 0))['data'] as Map;
    final second = (await run(args, 0))['data'] as Map;
    expect(first, second);
    expect(first['synthetic'], isTrue);
    expect(first['seed'], 17);
    final fixture = first['fixture'] as List;
    expect(fixture, isNotEmpty);
    final data = fixture.first as Map;
    expect(data.keys, unorderedEquals(['label', 'quantity']));
    expect(data['quantity'], inInclusiveRange(1, 8));
    expect(data['label'], isNot('fixture_input_value'));
    final empty = await run([
      'generate',
      'schema.yaml',
      '--scenario',
      'empty',
    ], 0);
    expect(empty['data']['fixture'], isEmpty);
    expect(root.listSync(), hasLength(1));
  });

  test('rejects unsafe schema locations and invalid options', () async {
    await run(['generate', '../outside.yaml'], 2);
    await run(['generate', 'schema.yaml', '--seed', 'NaN'], 2);
    await run(['generate', 'schema.yaml', '--scenario', 'unknown'], 2);
    expect(root.listSync(), isEmpty);
  });

  test(
    'generates an explicit error fixture with exact schema provenance',
    () async {
      final file = File(p.join(root.path, 'error.yaml'))
        ..writeAsStringSync('''
type: object
required: [detail, code]
properties:
  detail: {type: string, example: withheld_error_detail}
  code: {type: integer, minimum: 12, maximum: 12}
''');
      final before = file.readAsBytesSync();
      const command = [
        'generate',
        'error.yaml',
        '--seed',
        '17',
        '--scenario',
        'error',
      ];
      final result = await run(command, 0);
      final data = result['data'];
      expect(data['scenario'], 'error');
      expect(data['synthetic'], isTrue);
      expect(data['fixture']['code'], 12);
      expect(data['source'], {
        'format': 'standalone_schema',
        'path': 'error.yaml',
        'sha256': sha256.convert(before).toString(),
      });
      expect((await run(command, 0))['data'], data);
      expect(jsonEncode(result), isNot(contains('withheld_error_detail')));
      expect(file.readAsBytesSync(), before);
      file.writeAsStringSync('type: array\nitems: {type: object}\n');
      await run(command, 2);
    },
  );

  test(
    'emits null only for required fields with a nullable declaration',
    () async {
      final file = File(p.join(root.path, 'schema.yaml'))
        ..writeAsStringSync('''
type: object
required: [rows, metadata, label]
properties:
  label: {type: string, example: withheld_example}
  metadata: {type: object, nullable: true}
  rows:
    type: array
    minItems: 2
    maxItems: 2
    items:
      type: object
      required: [score, count]
      properties:
        score: {type: number, nullable: true}
        count: {type: integer, nullable: false, minimum: 3, maximum: 3}
        optional: {type: string, nullable: true}
''');
      const command = ['generate', 'schema.yaml', '--seed', '17'];
      final original = file.readAsBytesSync();
      final success = (await run(command, 0))['data']['fixture'];
      final response = await run([...command, '--scenario', 'nullables'], 0);
      final data = response['data'];
      final fixture = data['fixture'];
      expect(data['scenario'], 'nullables');
      expect(data['synthetic'], isTrue);
      expect(fixture['label'], success['label']);
      expect(fixture['metadata'], isNull);
      expect(success['metadata'], isEmpty);
      for (final row in (fixture['rows'] as List)) {
        expect(row, {'score': null, 'count': 3});
      }
      expect(jsonEncode(response), isNot(contains('withheld_example')));
      expect(file.readAsBytesSync(), original);
    },
  );
}
