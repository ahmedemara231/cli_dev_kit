import 'dart:convert';
import 'dart:io';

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
}
