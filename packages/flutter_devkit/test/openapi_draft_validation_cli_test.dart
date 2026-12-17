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

  Future<Map> validate(
    String definition,
    int expected, {
    String version = '3.1.0',
  }) async {
    final file = File(p.join(root.path, path))..writeAsStringSync(definition);
    final before = file.readAsBytesSync();
    final result = await run(['api', 'validate', path], expected);
    expect(file.readAsBytesSync(), before);
    expect(root.listSync().map((file) => file.path), [file.path]);
    if (expected != 2) {
      expect(result['data']['source'], {
        'format': 'openapi',
        'version': version,
        'path': path,
        'sha256': sha256.convert(before).toString(),
      });
    }
    return result;
  }

  test(
    'observes explicitly selected cursor continuation response fields',
    () async {
      final checked = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    parameters:
      - {name: cursor, in: query}
    get:
      x-devkit-pagination:
        mode: cursor
        position_parameter: cursor
        continuation: {response_status: '200', media_type: Application/JSON, property: next}
      responses:
        '200': {$ref: '#/components/responses/Page'}
    post:
      x-devkit-pagination:
        mode: cursor
        position_parameter: cursor
        continuation: {response_status: '200', media_type: application/json, property: missing}
      responses:
        '200': {$ref: '#/components/responses/Page'}
components:
  responses:
    Page:
      content:
        application/json:
          schema:
            type: object
            required: [next]
            properties:
              next: {type: [string, 'null'], example: withheld_token_example}
''', 4);
      final operations = {
        for (final op in checked['data']['operations'] as List)
          op['method']: op,
      };
      final get = operations['GET']['pagination_evidence'];
      expect(get['status'], 'observed');
      expect(get['continuation']['media_type'], 'application/json');
      expect(get['continuation_evidence'], {
        'status': 'observed',
        'types': ['null', 'string'],
        'nullable_by_type': true,
        'declared_required': true,
      });
      expect(get['runtime'], 'unverified');
      final post = operations['POST']['pagination_evidence'];
      expect(post['status'], 'partial');
      expect(
        post['continuation_evidence']['diagnostic'],
        'missing_continuation_property',
      );
      expect(jsonEncode(checked), isNot(contains('withheld_token_example')));
    },
  );

  test(
    'checks explicit pagination against effective query declarations',
    () async {
      final checked = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    parameters:
      - {name: cursor, in: query, schema: {type: string}}
    get:
      x-devkit-pagination: {mode: cursor, position_parameter: cursor, size_parameter: limit}
      parameters:
        - {name: limit, in: query, schema: {type: integer}}
      responses: {'200': {}}
    post:
      x-devkit-pagination: {mode: page, position_parameter: page}
      parameters:
        - {name: page, in: header}
      responses: {'200': {}}
    put:
      x-devkit-pagination: {mode: withheld_raw_mode, position_parameter: cursor}
      responses: {'200': {}}
    head:
      responses: {'200': {}}
''', 4);
      final operations = {
        for (final op in checked['data']['operations'] as List)
          op['method']: op,
      };
      expect(operations['GET']['pagination_evidence'], {
        'status': 'observed',
        'mode': 'cursor',
        'position_parameter': 'cursor',
        'size_parameter': 'limit',
        'runtime': 'unverified',
        'diagnostics': [],
      });
      expect(
        operations['POST']['pagination_evidence']['missing_query_parameters'],
        ['page'],
      );
      expect(operations['PUT']['pagination_evidence']['diagnostics'], [
        'invalid_pagination_declaration',
      ]);
      expect(operations['HEAD'], isNot(contains('pagination_evidence')));
      expect(jsonEncode(checked), isNot(contains('withheld_raw_mode')));
    },
  );

  test(
    'observes one parameter media schema and rejects ambiguous declarations',
    () async {
      final result = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    get:
      parameters:
        - name: filter
          in: query
          content:
            'Application/JSON; profile=withheld_profile':
              schema: {$ref: '#/components/schemas/Filter'}
              example: withheld_example
        - name: ambiguous
          in: query
          content:
            application/json: {schema: {type: object}}
            text/plain: {schema: {type: string}}
        - name: both
          in: query
          schema: {type: string}
          content:
            text/plain: {schema: {type: string}}
      responses: {'200': {}}
components:
  schemas:
    Filter: {type: [object, 'null']}
''', 4);
      final report =
          result['data']['operations'].single['parameter_schema_evidence'];
      final entries = {
        for (final entry in report['entries'] as List) entry['name']: entry,
      };
      expect(report['status'], 'partial');
      expect(entries['filter']['media_type'], 'application/json');
      expect(entries['filter']['types'], ['null', 'object']);
      expect(entries['filter']['nullable_by_type'], true);
      for (final name in ['ambiguous', 'both']) {
        expect(entries[name]['status'], 'partial');
        expect(entries[name]['diagnostics'], ['invalid_parameter_content']);
        expect(entries[name], isNot(contains('media_type')));
      }
      expect(jsonEncode(result), isNot(contains('withheld_')));
    },
  );

  test('compares known and unresolved request body requiredness', () async {
    String definition(Object? required, {bool missingReference = false}) =>
        jsonEncode({
          'openapi': '3.1.0',
          'paths': {
            '/items': {
              'post': {
                'requestBody': {
                  r'$ref': missingReference
                      ? '#/components/requestBodies/Missing'
                      : '#/components/requestBodies/Input',
                },
                'responses': {'200': {}},
              },
            },
            '/other': {
              'get': {
                'responses': {'200': {}},
              },
            },
          },
          'components': {
            'requestBodies': {
              'Input': {
                if (required != null) 'required': required,
                'content': {
                  'application/json': {
                    'schema': {'type': 'object'},
                  },
                },
              },
            },
          },
        });
    Map observed(Map report, String route) =>
        (report['data']['operations'] as List).cast<Map>().singleWhere(
              (row) => row['path'] == route,
            )['payload_schema_evidence']['request']['body_requiredness']
            as Map;
    final draft = await validate(definition(null), 0);
    expect(observed(draft, '/items'), {
      'status': 'defaulted',
      'required': false,
    });
    expect(observed(draft, '/other'), {'status': 'absent'});
    final invalid = await validate(definition('withheld_invalid_boolean'), 4);
    expect(observed(invalid, '/items')['status'], 'partial');
    expect(jsonEncode(invalid), isNot(contains('withheld_invalid_boolean')));
    final unresolved = await validate(
      definition(null, missingReference: true),
      4,
    );
    expect(observed(unresolved, '/items'), {'status': 'unresolved'});

    await run(['init'], 0);
    for (final (name, requirement) in [
      ('optional', null),
      ('required', true),
    ]) {
      final file = File(p.join(root.path, path))
        ..writeAsStringSync(definition(requirement));
      await run(['api', 'import', path, '--name', name], 0);
      file.deleteSync();
    }
    final stored = await run(['api', 'validate', 'required', '--stored'], 0);
    expect(observed(stored, '/items'), {
      'status': 'declared',
      'required': true,
    });
    final diff = await run(['api', 'diff', 'optional', 'required'], 4);
    final payload =
        diff['data']['changed'].single['payload_declaration_changes'] as Map;
    expect(payload['request_body_requiredness'], {
      'before': {'status': 'defaulted', 'required': false},
      'after': {'status': 'declared', 'required': true},
    });
    expect(payload['review_findings'], [
      {'in': 'request', 'code': 'request_body_requirement_added'},
    ]);
    final reverse = await run(['api', 'diff', 'required', 'optional'], 4);
    expect(
      reverse['data']['changed'].single['payload_declaration_changes'],
      isNot(contains('review_findings')),
    );
    File(p.join(root.path, path))
        .writeAsStringSync(definition(null, missingReference: true));
    await run(['api', 'import', path, '--name', 'unknown'], 0);
    final uncertain = await run(['api', 'diff', 'unknown', 'required'], 4);
    expect(
      uncertain['data']['changed'].single['payload_declaration_changes'],
      isNot(contains('review_findings')),
    );
  });

  test(
    'reports author-declared versions independently of the dialect',
    () async {
      final absent = await validate('openapi: 3.1.0\npaths: {}\n', 0);
      expect(absent['data']['api_version'], {'status': 'not_declared'});
      final invalid = await validate(
        jsonEncode({
          'openapi': '3.1.0',
          'info': {'version': 'withheld_invalid\nlabel'},
          'paths': {},
        }),
        0,
      );
      expect(invalid['data']['api_version']['status'], 'partial');
      expect(jsonEncode(invalid), isNot(contains('withheld_invalid')));

      await run(['init'], 0);
      for (final (id, label) in [
        ('old', '2026 Winter'),
        ('new', '2026 Winter+2'),
      ]) {
        File(p.join(root.path, path)).writeAsStringSync(
          jsonEncode({
            'openapi': '3.1.0',
            'info': {'title': 'Example', 'version': label},
            'paths': {},
          }),
        );
        final imported = await run(['api', 'import', path, '--name', id], 0);
        expect(imported['data']['api_version'], {
          'status': 'declared',
          'value': label,
        });
        expect(imported['data']['source']['version'], '3.1.0');
        File(p.join(root.path, path)).deleteSync();
        final stored = await run(['api', 'validate', id, '--stored'], 0);
        expect(stored['data']['api_version'], imported['data']['api_version']);
        final operations = await run(['api', 'operations', id], 0);
        expect(
          operations['data']['api_version'],
          imported['data']['api_version'],
        );
      }
      final diff = await run(['api', 'diff', 'old', 'new'], 0);
      expect(diff['data']['api_version_comparison'], {
        'before': {'status': 'declared', 'value': '2026 Winter'},
        'after': {'status': 'declared', 'value': '2026 Winter+2'},
        'changed': true,
      });
      expect(diff['data']['potential_breaking'], isFalse);
    },
  );

  test(
    'reports effective parameter schemas and preserves unresolved evidence',
    () async {
      final result = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    parameters:
      - {$ref: '#/components/parameters/Filter'}
    get:
      responses: {'200': {}}
    post:
      parameters:
        - name: filter
          in: query
          schema: {type: integer}
        - name: mode
          in: query
          schema: {$ref: '#/components/schemas/WithheldMissing'}
      responses: {'200': {}}
components:
  parameters:
    Filter:
      name: filter
      in: query
      schema: {$ref: '#/components/schemas/Search'}
  schemas:
    Search:
      type: [string, 'null']
      enum: [withheld_example, null]
''', 4);
      final operations = {
        for (final operation in result['data']['operations'] as List)
          operation['method']: operation,
      };
      final get = operations['GET']['parameter_schema_evidence'];
      final post = operations['POST']['parameter_schema_evidence'];
      expect(get['status'], 'observed');
      expect(get['entries'].single, {
        'name': 'filter',
        'in': 'query',
        'status': 'observed',
        'types': ['null', 'string'],
        'nullable_by_type': true,
        'diagnostics': [],
        'enum_value_count': 2,
      });
      expect(post['status'], 'partial');
      expect(post['entries'].first['types'], ['integer']);
      expect(post['entries'].last['diagnostics'], [
        'unresolved_schema_reference',
      ]);
      expect(jsonEncode(result), isNot(contains('withheld_example')));
      expect(jsonEncode(result), isNot(contains('WithheldMissing')));
    },
  );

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
      expect(data['source']['sha256'], inputDigest);
      expect(data['source']['path'], path);
      expect(data['schema_validation'], 'unverified');
      expect(stored.readAsBytesSync(), bytes);
    }

    file.writeAsStringSync('{"sample":true}');
    await run(['api', 'import', path, '--example', '--name', 'sample'], 0);
    await run(['api', 'validate', 'sample', '--stored'], 2);
  });

  test(
    'replays captured and legacy OpenAPI normalization with exact provenance',
    () async {
      await run(['init', '--protect', '.devkit/contracts/sealed.json'], 0);
      const manifest = '''
openapi: 3.1.0
paths:
  /items:
    get:
      operationId: readItems
      responses: {'200': {description: OK}}
''';
      final original = File(p.join(root.path, path))
        ..writeAsStringSync(manifest);
      final originalBytes = original.readAsBytesSync();
      final expectedSource = {
        'format': 'openapi',
        'version': '3.1.0',
        'path': path,
        'sha256': sha256.convert(originalBytes).toString(),
      };
      final directory = Directory(p.join(root.path, '.devkit', 'contracts'));
      final file = File(p.join(directory.path, 'captured.json'));
      const command = ['api', 'import', path, '--name', 'captured'];
      final preview = await run([...command, '--dry-run'], 0);
      await run(['api', 'import', path, '--name', 'sealed'], 2);
      expect(file.existsSync(), isFalse);
      expect(File(p.join(directory.path, 'sealed.json')).existsSync(), isFalse);
      final imported = await run(command, 0);
      expect(imported['data']['source'], expectedSource);
      expect(imported['data']['sha256'], preview['data']['sha256']);
      await run(command, 2);
      expect(original.readAsBytesSync(), originalBytes);
      original.renameSync(p.join(root.path, 'moved.yaml'));
      final bytes = file.readAsBytesSync();
      final capture = jsonDecode(utf8.decode(bytes)) as Map;
      expect(capture['devkit_kind'], 'openapi_contract');
      expect(capture['source'], expectedSource);
      final legacy = File(p.join(directory.path, 'legacy.json'))
        ..writeAsStringSync(jsonEncode(capture['document']));
      final operations = await run(['api', 'operations', 'captured'], 0);
      expect(operations['data']['operations'].single['id'], 'readItems');
      expect(operations['data']['source'], expectedSource);
      final validated = await run(['api', 'validate', 'legacy', '--stored'], 0);
      expect(validated['data'], isNot(contains('source')));
      final diff = await run(['api', 'diff', 'legacy', 'captured'], 0);
      expect(diff['data'], isNot(contains('before_source')));
      expect(diff['data']['after_source'], expectedSource);
      expect(diff['data']['unchanged'], 1);
      expect(
        diff['data']['before_record']['sha256'],
        sha256.convert(legacy.readAsBytesSync()).toString(),
      );
      expect(
        diff['data']['after_record']['sha256'],
        sha256.convert(bytes).toString(),
      );
      expect(file.readAsBytesSync(), bytes);

      capture['source']['path'] = '../withheld_escape.yaml';
      file.writeAsStringSync(jsonEncode(capture));
      for (final args in [
        ['api', 'operations', 'captured'],
        ['api', 'validate', 'captured', '--stored'],
        ['api', 'diff', 'legacy', 'captured'],
      ]) {
        final rejected = await run(args, 2);
        expect(jsonEncode(rejected), isNot(contains('withheld_escape')));
      }
    },
  );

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

  test('reports declared schema types for request and error media', () async {
    final checked = await validate(r'''
openapi: 3.1.0
paths:
  /items:
    post:
      requestBody:
        content:
          application/json:
            schema: {$ref: '#/components/schemas/Input'}
          application/octet-stream:
            example: withheld_sample
      responses:
        '201':
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Any'}
        '204': {description: Empty}
        '409': {$ref: '#/components/responses/Conflict'}
components:
  responses:
    Conflict:
      content:
        application/problem+json:
          schema: {$ref: '#/components/schemas/Problem'}
  schemas:
    Input:
      type: [object, 'null']
      example: withheld_sample
    Any: true
    Problem:
      type: object
      properties:
        message: {type: string, default: withheld_default}
''', 0);
    final data = checked['data'];
    expect(data['schema_validation'], 'unverified');
    final schemas = data['operations'].single['payload_schema_evidence'];
    expect(schemas['status'], 'observed');
    expect(schemas['request']['entries'], [
      {
        'media_type': 'application/json',
        'status': 'observed',
        'types': ['null', 'object'],
        'nullable_by_type': true,
        'diagnostics': [],
      },
      {
        'media_type': 'application/octet-stream',
        'status': 'not_declared',
        'types': [],
        'nullable_by_type': null,
        'diagnostics': [],
      },
    ]);
    expect(schemas['responses']['201']['entries'].single['diagnostics'], [
      'boolean_schema',
    ]);
    expect(schemas['responses']['204']['status'], 'none');
    expect(schemas['responses']['409']['entries'].single, {
      'media_type': 'application/problem+json',
      'status': 'observed',
      'types': ['object'],
      'nullable_by_type': false,
      'diagnostics': [],
      'object_properties': {
        'status': 'observed',
        'entries': [
          {
            'name': 'message',
            'declared_required': false,
            'status': 'observed',
            'types': ['string'],
            'nullable_by_type': false,
            'diagnostics': [],
          },
        ],
        'unlisted_required_count': 0,
        'withheld_property_count': 0,
        'diagnostics': [],
      },
    });
    final output = jsonEncode(checked);
    expect(output, isNot(contains('withheld_sample')));
    expect(output, isNot(contains('withheld_default')));

    await run(['init'], 0);
    await run(['api', 'import', path, '--name', 'payload'], 0);
    File(p.join(root.path, path)).renameSync(p.join(root.path, 'moved.yaml'));
    final stored = await run(['api', 'validate', 'payload', '--stored'], 0);
    expect(
      stored['data']['operations'].single['payload_schema_evidence'],
      schemas,
    );
  });

  test(
    'distinguishes OpenAPI 3.0 nullable and unresolved schema shapes',
    () async {
      final result = await validate(
        r'''
openapi: 3.0.3
paths:
  /items:
    post:
      requestBody:
        content:
          application/json:
            schema: {type: string, nullable: true}
          text/plain:
            schema: {nullable: true}
      responses:
        '400':
          content:
            application/problem+json:
              schema: {$ref: '#/components/schemas/Loop'}
            application/xml:
              schema: {oneOf: [{type: string}, {type: integer}]}
            text/plain:
              schema: {type: [string, 'null']}
components:
  schemas:
    Loop: {$ref: '#/components/schemas/Loop'}
''',
        4,
        version: '3.0.3',
      );
      final schemas =
          result['data']['operations'].single['payload_schema_evidence'];
      final request = schemas['request']['entries'] as List;
      expect(request.first['nullable_by_type'], true);
      expect(request.last['nullable_by_type'], isNull);
      expect(request.last['diagnostics'], ['schema_type_missing']);
      expect(
        (schemas['responses']['400']['entries'] as List).map(
          (entry) => entry['diagnostics'],
        ),
        [
          ['unresolved_schema_reference'],
          ['composed_schema_type'],
          ['invalid_type_declaration'],
        ],
      );
    },
  );

  test('bounds schema evidence across a whole document', () async {
    final result = await validate(
      jsonEncode({
        'openapi': '3.1.0',
        'paths': {
          for (var route = 0; route < 17; route++)
            '/items/$route': {
              'get': {
                'responses': {
                  '200': {
                    'content': {
                      for (var media = 0; media < 64; media++)
                        'application/x-fixture-$media': {
                          'schema': {'type': 'string'},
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
    final operations = result['data']['operations'] as List;
    final observed = [
      for (final operation in operations)
        operation['payload_schema_evidence']['responses']['200'] as Map,
    ];
    expect(
      observed.fold<int>(
        0,
        (count, row) => count + (row['entries'] as List).length,
      ),
      1024,
    );
    expect(observed.last['diagnostics'], ['schema_observation_limit']);
    expect(
      operations.last['media_type_evidence']['responses']['200']['types'],
      hasLength(64),
    );
  });

  test('reports bounded property, array item and enum declarations', () async {
    final checked = await validate(r'''
openapi: 3.1.0
paths:
  /entries:
    post:
      requestBody:
        content:
          application/json:
            schema:
              type: object
              required: [label, inherited]
              properties:
                label:
                  type: [string, 'null']
                  default: withheld_default
                mode:
                  type: string
                  enum: [withheld_one, withheld_two]
                'withheld_name@example.invalid': {type: string}
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                items: {$ref: '#/components/schemas/Entry'}
        '201':
          content:
            application/json:
              schema: {type: array}
        '206':
          content:
            application/json:
              schema:
                type: array
                prefixItems: [{type: string}]
        '422':
          content:
            application/problem+json:
              schema:
                type: object
                required: [message, message]
                properties:
                  message:
                    type: string
                    enum: withheld_invalid_enum
components:
  schemas:
    Entry:
      type: object
      properties:
        deep_field: {type: boolean}
''', 4);
    final data = checked['data'];
    expect(data['schema_validation'], 'unverified');
    final evidence = data['operations'].single['payload_schema_evidence'];
    final fields = evidence['request']['entries'].single['object_properties'];
    expect(fields['status'], 'partial');
    expect(fields['unlisted_required_count'], 1);
    expect(fields['withheld_property_count'], 1);
    final entries = fields['entries'] as List;
    expect(entries.map((entry) => entry['name']), ['label', 'mode']);
    expect(entries.map((entry) => entry['declared_required']), [true, false]);
    expect(entries.first['nullable_by_type'], true);
    expect(entries.last['enum_value_count'], 2);
    final items = evidence['responses']['200']['entries'].single['array_items'];
    expect(items['types'], ['object']);
    final nested = items['object_properties']['entries'].single;
    expect(nested['name'], 'deep_field');
    expect(nested['types'], ['boolean']);
    expect(
      evidence['responses']['201']['entries'].single['array_items']['status'],
      'not_declared',
    );
    expect(
      evidence['responses']['206']['entries']
          .single['array_items']['diagnostics'],
      ['unsupported_positional_items'],
    );
    final error = evidence['responses']['422']['entries'].single;
    expect(error['status'], 'partial');
    expect(error['object_properties']['diagnostics'], [
      'invalid_required_declaration',
    ]);
    final message = error['object_properties']['entries'].single;
    expect(message['declared_required'], isNull);
    expect(message['enum_value_count'], isNull);
    expect(message['diagnostics'], ['invalid_enum_declaration']);
    final output = jsonEncode(checked);
    for (final literal in [
      'withheld_default',
      'withheld_one',
      'withheld_two',
      'withheld_name@example.invalid',
      'withheld_invalid_enum',
    ]) {
      expect(output, isNot(contains(literal)));
    }
  });

  test('bounds immediate property evidence across the document', () async {
    final checked = await validate(
      jsonEncode({
        'openapi': '3.1.0',
        'paths': {
          for (var route = 0; route < 17; route++)
            '/items/$route': {
              'get': {
                'responses': {
                  '200': {
                    'content': {
                      'application/json': {
                        'schema': {
                          'type': 'object',
                          'properties': {
                            for (var field = 0; field < 64; field++)
                              'field_$field': {'type': 'string'},
                          },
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
    final operations = checked['data']['operations'] as List;
    final properties = [
      for (final operation in operations)
        operation['payload_schema_evidence']['responses']['200']['entries']
                .single['object_properties']
            as Map,
    ];
    expect(
      properties.fold<int>(
        0,
        (sum, row) => sum + (row['entries'] as List).length,
      ),
      1024,
    );
    expect(properties.last['entries'], isEmpty);
    expect(properties.last['diagnostics'], ['schema_detail_limit']);
  });

  test(
    'retains bounded nested payload shapes and recursive evidence',
    () async {
      final checked = await validate(r'''
openapi: 3.1.0
paths:
  /entries:
    get:
      responses:
        '200':
          content:
            application/json:
              schema:
                type: array
                items: {$ref: '#/components/schemas/Entry'}
components:
  schemas:
    Entry:
      type: object
      required: [primary]
      properties:
        dynamic: {$dynamicRef: '#withheld_dynamic'}
        children:
          type: array
          items: {$ref: '#/components/schemas/Entry'}
        primary: {$ref: '#/components/schemas/Label'}
        secondary: {$ref: '#/components/schemas/Label'}
    Label:
      type: object
      properties:
        text:
          type: [string, 'null']
          enum: [withheld_enum, null]
''', 4);
      final evidence =
          checked['data']['operations'].single['payload_schema_evidence'];
      final items =
          evidence['responses']['200']['entries'].single['array_items'];
      final fields = {
        for (final item in items['object_properties']['entries'] as List)
          item['name']: item,
      };
      expect(fields['children']['array_items']['diagnostics'], [
        'recursive_schema_reference',
      ]);
      expect(fields['dynamic']['diagnostics'], ['unresolved_schema_reference']);
      expect(fields['primary']['declared_required'], true);
      expect(fields['secondary']['declared_required'], false);
      for (final label in [fields['primary'], fields['secondary']]) {
        final text = label['object_properties']['entries'].single;
        expect(text['nullable_by_type'], true);
        expect(text['enum_value_count'], 2);
        expect(text['status'], 'observed');
      }
      final output = jsonEncode(checked);
      expect(output, isNot(contains('withheld_dynamic')));
      expect(output, isNot(contains('withheld_enum')));
    },
  );

  test(
    'preserves declared type at the nested observation depth boundary',
    () async {
      Map<String, Object?> nested(int depth) => depth == 0
          ? {'type': 'integer'}
          : {
              'type': 'object',
              'properties': {'child_$depth': nested(depth - 1)},
            };
      final checked = await validate(
        jsonEncode({
          'openapi': '3.1.0',
          'paths': {
            '/items': {
              'get': {
                'responses': {
                  '200': {
                    'content': {
                      'application/json': {'schema': nested(6)},
                    },
                  },
                },
              },
            },
          },
        }),
        4,
      );
      final evidence =
          checked['data']['operations'].single['payload_schema_evidence'];
      Map shape = evidence['responses']['200']['entries'].single as Map;
      for (var depth = 6; depth > 2; depth--) {
        expect(shape['status'], 'partial');
        shape = shape['object_properties']['entries'].single as Map;
        expect(shape['name'], 'child_$depth');
      }
      expect(shape['types'], ['object']);
      expect(shape['diagnostics'], ['schema_depth_limit']);
      expect(shape, isNot(contains('object_properties')));
      expect(jsonEncode(checked), isNot(contains('child_2')));
    },
  );

  test('leaves custom schema dialects and reference constraints unresolved', () async {
    const definition = r'''
openapi: 3.1.0
paths:
  /items:
    get:
      responses:
        default:
          content:
            application/json:
              schema: {$ref: '#/components/schemas/Value', type: string}
            application/problem+json:
              schema: {$ref: 'https://example.invalid/withheld_reference'}
components:
  schemas:
    Value: {type: [number, 'null']}
''';
    for (final custom in [false, true]) {
      final checked = await validate(
        custom
            ? 'jsonSchemaDialect: https://example.invalid/withheld_dialect\n$definition'
            : definition,
        4,
      );
      final schemas =
          checked['data']['operations'].single['payload_schema_evidence'];
      final entries = schemas['responses']['default']['entries'] as List;
      final reason = custom
          ? 'unsupported_schema_dialect'
          : 'unresolved_schema_reference';
      expect(entries.map((entry) => entry['diagnostics']), [
        [reason],
        [reason],
      ]);
      expect(
        entries.map((entry) => entry['nullable_by_type']),
        everyElement(isNull),
      );
      expect(jsonEncode(checked), isNot(contains('withheld_')));
    }
  });

  test('reports OpenAPI security alternatives and operation overrides without authorization data', () async {
    final result = await validate(r'''
openapi: 3.1.0
security:
  - ProjectKey: []
  - OAuthAlias: [withheld_scope]
components:
  securitySchemes:
    ProjectKey:
      type: apiKey
      in: header
      name: withheld_header
    OAuthAlias: {$ref: '#/components/securitySchemes/OAuth'}
    OAuth:
      type: oauth2
      flows:
        clientCredentials:
          tokenUrl: https://withheld_server.invalid/oauth
          scopes: {withheld_scope: withheld_description}
    External: {$ref: 'https://withheld_source.invalid/security'}
paths:
  /items:
    get:
      responses: {'200': {description: OK}}
    post:
      security: []
      responses: {'201': {description: Added}}
    delete:
      security:
        - {}
        - Missing: []
        - External: []
      responses: {'204': {description: Removed}}
''', 4);
    final ops = {
      for (final row in (result['data']['operations'] as List).cast<Map>())
        row['method']: row['security_evidence'] as Map,
    };
    final get = ops['GET']!;
    expect(get['source'], 'document');
    expect(get['enforcement'], 'unverified');
    expect(get['declares_anonymous_alternative'], isFalse);
    expect(get['alternatives'], [
      {
        'status': 'observed',
        'requirements': [
          {
            'name': 'ProjectKey',
            'type': 'apiKey',
            'location': 'header',
            'status': 'observed',
            'requirement_count': 0,
          },
        ],
      },
      {
        'status': 'observed',
        'requirements': [
          {
            'name': 'OAuthAlias',
            'type': 'oauth2',
            'status': 'observed',
            'requirement_count': 1,
          },
        ],
      },
    ]);
    final post = ops['POST']!;
    expect(post['source'], 'operation');
    expect(post['declares_anonymous_alternative'], isTrue);
    expect(post['alternatives'], isEmpty);
    final delete = ops['DELETE']!;
    expect(delete['source'], 'operation');
    expect(delete['status'], 'partial');
    expect(delete['declares_anonymous_alternative'], isTrue);
    final alternatives = delete['alternatives'] as List;
    expect(alternatives.map((row) => row['status']), [
      'observed',
      'partial',
      'partial',
    ]);
    expect(alternatives[1]['requirements'][0]['status'], 'unresolved_scheme');
    expect(jsonEncode(result), isNot(contains('withheld_')));
  });

  test('preserves partial security evidence for malformed or over-limit alternatives', () async {
    final result = await validate(
      jsonEncode({
        'openapi': '3.1.0',
        'security': [
          {'TooMany': List.filled(65, 'withheld_scope')},
          {for (var i = 0; i < 17; i++) 'example$i': []},
        ],
        'paths': {
          '/items': {
            'get': {
              'responses': {
                '200': {'description': 'OK'},
              },
            },
          },
        },
      }),
      4,
    );
    final operation = (result['data']['operations'] as List).single;
    final security = operation['security_evidence'];
    expect(security['status'], 'partial');
    expect(
      security['alternatives'][0]['requirements'][0]['status'],
      'invalid_scheme_requirements',
    );
    expect(security['alternatives'][1]['status'], 'invalid_alternative');
    expect(jsonEncode(result), isNot(contains('withheld_scope')));
  });
}
