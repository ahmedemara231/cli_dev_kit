import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  const path = 'api draft.yaml';

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-api-validate-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map> run(List<String> args, int expected) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', ...args]);
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: output.toString());
    return jsonDecode(output.toString()) as Map;
  }

  Future<Map> validate(String definition, int expected) async {
    final file = File(p.join(root.path, path))..writeAsStringSync(definition);
    final before = file.readAsBytesSync();
    final result = await run(['api', 'validate', path], expected);
    expect(file.readAsBytesSync(), before);
    expect(root.listSync().map((file) => file.path), [file.path]);
    if (expected != 2) {
      expect(result['data']['source'], {
        'format': 'openapi',
        'version': '3.1.0',
        'path': path,
        'sha256': sha256.convert(before).toString(),
      });
    }
    return result;
  }

  test(
    'checks explicit local OpenAPI parameter declarations without importing',
    () async {
      final result = await validate(r'''
openapi: 3.1.0
info: {title: selected_private_title, version: '1'}
paths:
  '/items/{id}': {$ref: '#/components/pathItems/Item'}
components:
  pathItems:
    Item:
      parameters:
        - {$ref: '#/components/parameters/ItemId'}
        - {name: page, in: query, required: true}
      get:
        operationId: readItem
        parameters:
          - {name: page, in: query}
        responses:
          '200':
            description: selected_private_description
  parameters:
    ItemId: {name: id, in: path, required: true}
''', 0);
      final data = result['data'] as Map;
      expect(data['status'], 'checked');
      expect(data['schema_validation'], 'unverified');
      expect(data['validation_scope'], 'operation_declarations');
      final operation = (data['operations'] as List).single as Map;
      expect(operation['id'], 'readItem');
      expect(operation['parameters'], [
        {'name': 'id', 'in': 'path', 'required': true},
        {'name': 'page', 'in': 'query', 'required': false},
      ]);
      expect(operation['path_diagnostics'], isEmpty);
      expect(jsonEncode(result), isNot(contains('selected_private_')));
    },
  );

  test(
    'reports template gaps and redacts unresolved parameter references',
    () async {
      final result = await validate(r'''
openapi: 3.1.0
paths:
  '/items/{id}':
    get:
      parameters:
        - {name: stale, in: path, required: true}
        - {$ref: 'https://example.invalid/unpublished_parameter'}
      responses: {'200': {description: OK}}
  '/missing/{id':
    get:
      responses: {'200': {description: OK}}
  '/verify/{slug}':
    get:
      responses: {'200': {description: OK}}
''', 4);
      final operations = (result['data']['operations'] as List).cast<Map>();
      expect(operations.first['path_diagnostics'], [
        {'code': 'path_parameter_unconfirmed', 'name': 'id'},
        {'code': 'unused_path_parameter', 'name': 'stale'},
      ]);
      expect(operations.first['parameter_diagnostics'], [
        {'code': 'unresolved_reference', 'scope': 'operation', 'index': 1},
      ]);
      expect(operations[1]['path_diagnostics'], [
        {'code': 'malformed_path_template'},
      ]);
      expect(operations.last['path_diagnostics'], [
        {'code': 'missing_path_parameter', 'name': 'slug'},
      ]);
      expect(jsonEncode(result), isNot(contains('unpublished_parameter')));
    },
  );

  test(
    'rejects unsupported versions, unsafe paths, and malformed operations',
    () async {
      for (final draft in [
        'swagger: "2.0"\npaths: {}',
        r'''
openapi: 3.1.0
paths:
  private_route:
    get: {responses: {'200': {description: OK}}}
''',
        r'''
openapi: 3.1.0
paths:
  /items:
    get: {responses: {private_status: {description: Invalid}}}
''',
      ]) {
        final result = await validate(draft, 2);
        expect(jsonEncode(result), isNot(contains('private_')));
      }
    },
  );

  test(
    'checks local references without treating literal examples as references',
    () async {
      final result = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    post:
      requestBody: {$ref: '#/components/requestBodies/Payload'}
      responses:
        default: {$ref: '#/components/responses/Fallback'}
components:
  requestBodies:
    Payload:
      content:
        application/json:
          schema: {$ref: '#/components/schemas/Request'}
          example: {$ref: 'https://example.invalid/literal_unpublished'}
  responses:
    Fallback:
      description: Fallback
      content:
        application/json:
          schema: {$dynamicRef: '#unpublished_dynamic'}
  schemas:
    Request:
      type: object
      properties:
        example: {$ref: '#/components/schemas/Related'}
      example: {$ref: 'https://example.invalid/literal_unpublished'}
    Related: {$ref: '#/components/schemas/Request'}
''', 4);
      final operation = (result['data']['operations'] as List).single;
      expect(operation['reference_evidence'], {
        'status': 'partial',
        'local_targets': 4,
        'unresolved_references': 1,
        'limit_reached': false,
      });
      expect(jsonEncode(result), isNot(contains('unpublished')));
    },
  );

  test('reports an explicit reference observation limit', () async {
    final result = await validate(
      jsonEncode({
        'openapi': '3.1.0',
        'paths': {
          '/items': {
            'get': {
              'responses': {
                '200': {
                  'description': 'Recorded',
                  'content': {
                    'application/json': {
                      'schema': {
                        'allOf': List.filled(2200, {'type': 'object'}),
                      },
                    },
                  },
                },
              },
            },
          },
        },
      }),
      4,
    );
    final operation = (result['data']['operations'] as List).single;
    expect(operation['reference_evidence']['limit_reached'], isTrue);
    expect(result['data']['schema_validation'], 'unverified');
  });

  test('binds exact stored API records and keeps captured original provenance distinct', () async {
    await run(['init'], 0);
    final file = File(p.join(root.path, path));
    final fixtures = [
      (
        name: 'openapi',
        format: 'openapi',
        version: '3.1.0',
        importCode: 0,
        validationCode: 0,
        body: 'openapi: 3.1.0\npaths: {}\n',
      ),
      (
        name: 'swagger',
        format: 'swagger',
        version: '2.0',
        importCode: 0,
        validationCode: 0,
        body: "swagger: '2.0'\npaths: {}\n",
      ),
      (
        name: 'postman',
        format: 'postman',
        version: '2.1.0',
        importCode: 4,
        validationCode: 4,
        body: jsonEncode({
          'info': {
            'schema': 'https://schema.getpostman.com/json/collection/v2.1.0/collection.json',
          },
          'item': [
            {'request': 'https://fixture.invalid/path'},
          ],
        }),
      ),
    ];
    for (final fixture in fixtures) {
      file.writeAsStringSync(fixture.body);
      final inputDigest = sha256.convert(file.readAsBytesSync()).toString();
      await run([
        'api',
        'import',
        path,
        '--name',
        fixture.name,
      ], fixture.importCode);
      file.deleteSync();
      final relative = '.devkit/contracts/${fixture.name}.json';
      final stored = File(p.joinAll([root.path, ...relative.split('/')]));
      final bytes = stored.readAsBytesSync();
      final result = await run([
        'api',
        'validate',
        fixture.name,
        '--stored',
      ], fixture.validationCode);
      final data = result['data'] as Map;
      expect(data['stored_record'], {
        'path': relative,
        'sha256': sha256.convert(bytes).toString(),
        'format': fixture.format,
        'version': fixture.version,
      });
      if (fixture.format == 'openapi') {
        expect(data, isNot(contains('source')));
      } else {
        expect(data['source']['sha256'], inputDigest);
        expect(data['source']['path'], path);
      }
      expect(data['schema_validation'], 'unverified');
      expect(stored.readAsBytesSync(), bytes);
    }

    file.writeAsStringSync('{"sample":true}');
    await run(['api', 'import', path, '--example', '--name', 'sample'], 0);
    await run(['api', 'validate', 'sample', '--stored'], 2);
  });

  test(
    'reports local request and response media types without payload details',
    () async {
      final response = await validate(r'''
openapi: 3.1.0
paths:
  /uploads:
    post:
      requestBody: {$ref: '#/components/requestBodies/Upload'}
      responses:
        '201': {$ref: '#/components/responses/Created'}
        '204': {description: No content}
        '404': {$ref: 'https://example.invalid/withheld_target'}
components:
  requestBodies:
    Upload:
      content:
        'Multipart/Form-Data; boundary=withheld_boundary':
          schema: {type: object}
        application/json:
          example: withheld_example
  responses:
    Created:
      description: Created
      content:
        application/problem+json:
          schema: {type: object}
        'text/*':
          example: withheld_example
''', 4);
      final operation = (response['data']['operations'] as List).single as Map;
      final evidence = operation['media_type_evidence'] as Map;
      expect(evidence['status'], 'partial');
      expect(evidence['request'], {
        'status': 'observed',
        'types': ['application/json', 'multipart/form-data'],
        'parameterized_entries': 1,
        'diagnostics': [],
      });
      expect(evidence['responses']['201']['types'], [
        'application/problem+json',
        'text/*',
      ]);
      expect(evidence['responses']['204']['status'], 'none');
      expect(evidence['responses']['404'], {
        'status': 'partial',
        'types': [],
        'parameterized_entries': 0,
        'diagnostics': ['unresolved_content_reference'],
      });
      expect(jsonEncode(response), isNot(contains('withheld_')));
    },
  );

  test(
    'flags malformed media types and caps individual content maps',
    () async {
      final result = await validate(
        jsonEncode({
          'openapi': '3.1.0',
          'paths': {
            '/items': {
              'post': {
                'requestBody': {
                  'content': {'invalid type': {}, 'application/json': {}},
                },
                'responses': {
                  '200': {
                    'description': 'Example',
                    'content': {
                      for (var i = 0; i < 65; i++) 'application/example$i': {},
                    },
                  },
                },
              },
            },
          },
        }),
        4,
      );
      final operation = (result['data']['operations'] as List).single;
      final media = operation['media_type_evidence'];
      expect(media['request']['types'], ['application/json']);
      expect(media['request']['diagnostics'], ['invalid_media_type_entry']);
      expect(media['responses']['200']['diagnostics'], [
        'content_limit_exceeded',
      ]);
    },
  );
}
