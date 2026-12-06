import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const source = 'swagger source.yaml';

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-swagger-'));
  tearDown(() => root.deleteSync(recursive: true));

  File write(String contents) =>
      File(p.join(root.path, source))..writeAsStringSync(contents);

  Future<Map<String, dynamic>> inspect(String file, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final status = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      'api',
      'inspect',
      file,
    ]);
    expect(errors.toString(), isEmpty);
    expect(status, expected, reason: output.toString());
    return jsonDecode(output.toString()) as Map<String, dynamic>;
  }

  test(
    'normalizes ordered Swagger operations from exact selected YAML bytes',
    () async {
      final file = write(r'''
swagger: '2.0'
info: {title: Synthetic inventory, version: '1'}
host: hidden_host.invalid
parameters:
  shared/limit: {in: query, name: limit, type: integer, required: true}
paths:
  /items/{id}:
    parameters:
      - {name: id, in: path, required: true, type: integer}
      - {$ref: '#/parameters/shared~1limit'}
    post:
      operationId: updateItem
      parameters:
        - {name: limit, in: query, type: integer}
        - {name: payload, in: body, schema: {type: object}}
      responses:
        201: {description: internal_response_text}
        default: {description: fallback_details}
    get:
      operationId: readItem
      responses: {'200': {description: Found}}
''');
      final bytes = file.readAsBytesSync();
      final report = await inspect(source, 0);
      final data = report['data'] as Map;
      expect(data['status'], 'observed');
      expect(data['source'], {
        'format': 'swagger',
        'version': '2.0',
        'path': source,
        'sha256': sha256.convert(bytes).toString(),
      });
      final operations = (data['operations'] as List).cast<Map>();
      expect(operations.map((op) => op['method']), ['GET', 'POST']);
      expect(operations.first, {
        'id': 'readItem',
        'method': 'GET',
        'path': '/items/{id}',
        'responses': ['200'],
        'response_diagnostics': [],
        'parameters': [
          {'name': 'id', 'in': 'path', 'required': true},
          {'name': 'limit', 'in': 'query', 'required': true},
        ],
        'parameter_diagnostics': [],
        'requestBody': false,
      });
      expect(operations.last['parameters'], [
        {'name': 'payload', 'in': 'body', 'required': false},
        {'name': 'id', 'in': 'path', 'required': true},
        {'name': 'limit', 'in': 'query', 'required': false},
      ]);
      expect(operations.last['responses'], ['201', 'default']);
      expect(operations.last['requestBody'], isTrue);
      expect(jsonEncode(report), isNot(contains('hidden_host')));
      expect(jsonEncode(report), isNot(contains('internal_response_text')));
      expect(file.readAsBytesSync(), bytes);
      expect(root.listSync().map((entry) => entry.path), [file.path]);
    },
  );

  test(
    'keeps unresolved refs and conflicting body declarations partial',
    () async {
      write(r'''
swagger: '2.0'
parameters:
  a: {$ref: '#/parameters/b'}
  b: {$ref: '#/parameters/a'}
paths:
  /items:
    get:
      parameters:
        - {$ref: '#/parameters/a'}
        - {$ref: 'https://example.invalid/unpublished_reference'}
      responses:
        '200': {$ref: '#/responses/Unreviewed'}
    post:
      parameters:
        - {name: document, in: body}
        - {name: attachment, in: formData}
      responses: {'201': {description: Created}}
''');
      final report = await inspect(source, 4);
      final operations = (report['data']['operations'] as List).cast<Map>();
      expect(operations.first['parameter_diagnostics'], [
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': 0},
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': 1},
      ]);
      expect(operations.first['response_diagnostics'], [
        {'code': 'unresolved_response_reference', 'status': '200'},
      ]);
      expect(operations.last['parameter_diagnostics'], [
        {'code': 'conflicting_request_body_parameters', 'scope': 'effective'},
      ]);
      for (final operation in operations) {
        expect(operation['requestBody'], isNull);
      }
      expect(jsonEncode(report), isNot(contains('unpublished_reference')));
      expect(jsonEncode(report), isNot(contains('Unreviewed')));
    },
  );

  test('rejects malformed, unsupported and oversized operation inventories', () async {
    const validVersion = "swagger: '2.0'\n";
    final inputs = [
      'openapi: 3.1.0\npaths: {}\n',
      '${validVersion}paths: {private_route: {get: {responses: {200: {description: OK}}}}}\n',
      '${validVersion}paths: {/items: {trace: {}}}\n',
      "${validVersion}paths: {/items: {\$ref: 'hidden.yaml'}}\n",
      '${validVersion}paths: {/items: {get: {responses: {200: false}}}}\n',
      '''
${validVersion}paths:
  /items:
    get:
      responses:
        200: {description: first}
        '200': {description: second}
''',
      jsonEncode({
        'swagger': '2.0',
        'paths': {for (var i = 0; i <= 256; i++) '/entry$i': {}},
      }),
    ];
    for (final input in inputs) {
      final file = write(input);
      final before = file.readAsBytesSync();
      final rejected = await inspect(source, 2);
      expect(jsonEncode(rejected), isNot(contains('private_route')));
      expect(jsonEncode(rejected), isNot(contains('hidden.yaml')));
      expect(file.readAsBytesSync(), before);
    }
    await inspect('../outside.yaml', 2);
    expect(root.listSync(), hasLength(1));
  });
}
