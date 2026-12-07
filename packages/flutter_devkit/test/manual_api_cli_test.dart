import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const path = 'manual api.yaml';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-manual-api-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map> inspect(String input, int expected) async {
    final file = File(p.join(root.path, path))..writeAsStringSync(input);
    final bytes = file.readAsBytesSync();
    final stdout = StringBuffer();
    final stderr = StringBuffer();
    final code = await DevKitCli(stdout: stdout, stderr: stderr).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      'api',
      'inspect',
      path,
    ]);
    expect(code, expected, reason: stdout.toString());
    expect(stderr.toString(), isEmpty);
    expect(file.readAsBytesSync(), bytes);
    expect(root.listSync().map((file) => file.path), [file.path]);
    final data = (jsonDecode(stdout.toString()) as Map)['data'] as Map;
    if (expected != 2) {
      expect(data['source'], {
        'format': 'manual_api',
        'schema_version': 1,
        'path': path,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    return data;
  }

  test(
    'reports literal manual declarations with exact original provenance',
    () async {
      final result = await inspect(r'''
schema_version: 1
kind: manual_api_contract
operations:
  - id: readItem
    method: GET
    path: '/items/{id}'
    parameters:
      - {name: id, in: path, required: true}
      - {name: limit, in: query, required: false}
    request_media_types: []
    responses: [200, default]
  - id: upload
    method: POST
    path: /uploads
    parameters: []
    request_media_types: ['Multipart/Form-Data; boundary=withheld_boundary']
    responses: [201]
''', 0);
      expect(result['authority'], 'manual_declaration');
      expect(result['schema_validation'], 'unverified');
      final operations = (result['operations'] as List).cast<Map>();
      expect(operations.first['responses'], ['200', 'default']);
      expect(operations.first['parameters'], [
        {'name': 'id', 'in': 'path', 'required': true},
        {'name': 'limit', 'in': 'query', 'required': false},
      ]);
      expect(operations.first['request_media_types']['types'], isEmpty);
      expect(operations.last['request_media_types'], {
        'types': ['multipart/form-data'],
        'parameterized_entries': 1,
      });
      expect(operations.map((op) => op['diagnostics']), everyElement(isEmpty));
      expect(jsonEncode(result), isNot(contains('withheld_boundary')));
    },
  );

  test('retains explicit unknowns and reports known path gaps', () async {
    final result = await inspect(r'''
schema_version: 1
kind: manual_api_contract
operations:
  - id: missingDetails
    method: GET
    path: '/items/{id}'
    parameters: null
    request_media_types: null
    responses: null
  - id: incompletePath
    method: PUT
    path: '/items/{id}'
    parameters:
      - {name: unrelated, in: path, required: false}
      - {name: limit, in: query, required: null}
    request_media_types: []
    responses: []
''', 4);
    final operations = (result['operations'] as List).cast<Map>();
    expect(operations.first['diagnostics'], [
      {'code': 'parameters_unknown'},
      {'code': 'request_media_types_unknown'},
      {'code': 'responses_unknown'},
    ]);
    expect(operations.first['responses'], isNull);
    expect(operations.last['responses'], isEmpty);
    expect(operations.last['diagnostics'], [
      {'code': 'missing_path_parameter', 'name': 'id'},
      {'code': 'unused_path_parameter', 'name': 'unrelated'},
      {'code': 'parameter_requiredness_unknown', 'name': 'limit'},
      {'code': 'path_parameter_requires_review', 'name': 'unrelated'},
    ]);
  });

  test(
    'rejects malformed and ambiguous declarations without echoing their text',
    () async {
      final operation = {
        'id': 'readItem',
        'method': 'GET',
        'path': '/items',
        'parameters': [],
        'request_media_types': [],
        'responses': [200],
      };
      for (final inputs in [
        [
          operation,
          {...operation, 'id': 'duplicate_route'},
        ],
        [
          {...operation, 'path': '/{withheld_bad_route'},
        ],
        [
          {
            ...operation,
            'responses': [200, '200'],
          },
        ],
        [
          {...operation, 'withheld_extra_field': true},
        ],
      ]) {
        final result = await inspect(
          jsonEncode({
            'schema_version': 1,
            'kind': 'manual_api_contract',
            'operations': inputs,
          }),
          2,
        );
        expect(result, isEmpty);
      }
    },
  );
}
